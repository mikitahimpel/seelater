import * as Context from "effect/Context";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";

export type Value = string | number | boolean | null | Uint8Array;

export type Row = Readonly<Record<string, unknown>>;

export interface Statement {
  readonly sql: string;
  readonly params: ReadonlyArray<Value>;
}

export const statement = (sql: string, ...params: ReadonlyArray<Value>): Statement => ({
  sql,
  params,
});

export const sql = (strings: TemplateStringsArray, ...params: ReadonlyArray<Value>): Statement =>
  statement(strings.join("?"), ...params);

export interface RunResult {
  readonly changes: number;
  readonly lastRowId: number;
  readonly rows: ReadonlyArray<Row>;
}

export type DatabaseOperation = "all" | "first" | "run" | "batch" | "exec" | "decode";

export class DatabaseError extends Data.TaggedError("DatabaseError")<{
  readonly operation: DatabaseOperation;
  readonly sql: string;
  readonly cause: unknown;
}> {}

export interface D1Binding {
  prepare(query: string): D1BindingStatement;
  batch(statements: Array<D1BindingStatement>): Promise<Array<D1BindingResult>>;
  exec(query: string): Promise<unknown>;
}

export interface D1BindingStatement {
  bind(...values: Array<unknown>): D1BindingStatement;
  all(): Promise<D1BindingResult>;
  first(): Promise<Record<string, unknown> | null>;
  run(): Promise<D1BindingResult>;
}

export interface D1BindingResult {
  readonly results?: Array<unknown>;
  readonly meta: { readonly changes: number; readonly last_row_id: number };
}

export class Database extends Context.Service<
  Database,
  {
    readonly all: (statement: Statement) => Effect.Effect<ReadonlyArray<Row>, DatabaseError>;
    readonly first: (statement: Statement) => Effect.Effect<Option.Option<Row>, DatabaseError>;
    readonly run: (statement: Statement) => Effect.Effect<RunResult, DatabaseError>;
    readonly batch: (
      statements: ReadonlyArray<Statement>,
    ) => Effect.Effect<ReadonlyArray<RunResult>, DatabaseError>;
    readonly exec: (sql: string) => Effect.Effect<void, DatabaseError>;
  }
>()("@seelater/backend-platform/Database") {}

const toRunResult = (result: D1BindingResult): RunResult => ({
  changes: result.meta.changes,
  lastRowId: result.meta.last_row_id,
  rows: (result.results ?? []) as ReadonlyArray<Row>,
});

export const make = (d1: D1Binding): Database["Service"] => {
  const prepare = (s: Statement) => d1.prepare(s.sql).bind(...s.params);
  const call = <A>(operation: DatabaseOperation, sql: string, f: () => Promise<A>) =>
    Effect.tryPromise({
      try: f,
      catch: (cause) => new DatabaseError({ operation, sql, cause }),
    });
  return {
    all: (s) =>
      call("all", s.sql, () => prepare(s).all()).pipe(
        Effect.map((result) => (result.results ?? []) as ReadonlyArray<Row>),
      ),
    first: (s) =>
      call("first", s.sql, () => prepare(s).first()).pipe(Effect.map(Option.fromNullishOr)),
    run: (s) => call("run", s.sql, () => prepare(s).run()).pipe(Effect.map(toRunResult)),
    batch: (statements) =>
      statements.length === 0
        ? Effect.succeed([])
        : call("batch", statements.map((s) => s.sql).join(";\n"), () =>
            d1.batch(statements.map(prepare)),
          ).pipe(Effect.map((results) => results.map(toRunResult))),
    exec: (sql) => call("exec", sql, () => d1.exec(sql)).pipe(Effect.asVoid),
  };
};

export const layer = (d1: D1Binding): Layer.Layer<Database> => Layer.succeed(Database)(make(d1));

const decodeRow =
  <S extends Schema.Constraint>(schema: S, s: Statement) =>
  (row: Row): Effect.Effect<S["Type"], DatabaseError, S["DecodingServices"]> =>
    Schema.decodeUnknownEffect(schema)(row).pipe(
      Effect.mapError((cause) => new DatabaseError({ operation: "decode", sql: s.sql, cause })),
    );

export const query =
  <S extends Schema.Constraint>(schema: S) =>
  (
    s: Statement,
  ): Effect.Effect<ReadonlyArray<S["Type"]>, DatabaseError, Database | S["DecodingServices"]> =>
    Database.use((db) => db.all(s)).pipe(
      Effect.flatMap((rows) => Effect.forEach(rows, decodeRow(schema, s))),
    );

export const decodeReturned =
  <S extends Schema.Constraint>(schema: S, s: Statement) =>
  (
    result: RunResult,
  ): Effect.Effect<ReadonlyArray<S["Type"]>, DatabaseError, S["DecodingServices"]> =>
    Effect.forEach(result.rows, decodeRow(schema, s));

export const queryFirst =
  <S extends Schema.Constraint>(schema: S) =>
  (
    s: Statement,
  ): Effect.Effect<Option.Option<S["Type"]>, DatabaseError, Database | S["DecodingServices"]> =>
    Database.use((db) => db.first(s)).pipe(
      Effect.flatMap(
        Option.match({
          onNone: () => Effect.succeedNone,
          onSome: (row) => Effect.asSome(decodeRow(schema, s)(row)),
        }),
      ),
    );
