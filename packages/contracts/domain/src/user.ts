import { Schema } from "effect";
import * as Timestamp from "./timestamp.ts";

export const UserId = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty()),
  Schema.brand("UserId"),
).annotate({ identifier: "UserId" });
export type UserId = typeof UserId.Type;

export const UserRole = Schema.Literals(["owner", "member"]).annotate({ identifier: "UserRole" });
export type UserRole = typeof UserRole.Type;

export const DisplayName = Schema.String.pipe(
  Schema.check(Schema.isNonEmpty(), Schema.isMaxLength(100)),
).annotate({ identifier: "DisplayName" });

const Count = Schema.Int.pipe(Schema.check(Schema.isGreaterThanOrEqualTo(0)));

export const DailyAiQuota = Schema.NullOr(Count).annotate({ identifier: "DailyAiQuota" });
export type DailyAiQuota = typeof DailyAiQuota.Type;

export const defaultMemberDailyAiQuota = 200;

export const User = Schema.Struct({
  id: UserId,
  displayName: DisplayName,
  role: UserRole,
  createdAt: Timestamp.Timestamp,
  dailyAiQuota: DailyAiQuota,
}).annotate({ identifier: "User" });
export type User = typeof User.Type;

export const AiUsage = Schema.Struct({
  dailyQuota: DailyAiQuota,
  usedToday: Count,
  waiting: Count,
  resetsAt: Timestamp.Timestamp,
}).annotate({ identifier: "AiUsage" });
export type AiUsage = typeof AiUsage.Type;

export const Account = Schema.Struct({
  ...User.fields,
  ai: AiUsage,
}).annotate({ identifier: "Account" });
export type Account = typeof Account.Type;
