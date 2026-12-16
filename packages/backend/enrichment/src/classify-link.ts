import * as AnthropicClient from "@effect/ai-anthropic/AnthropicClient";
import * as AnthropicLanguageModel from "@effect/ai-anthropic/AnthropicLanguageModel";
import * as AnthropicConfig from "@seelater/backend-platform/anthropic-config";
import * as Link from "@seelater/contracts-domain/link";
import * as Tag from "@seelater/contracts-domain/tag";
import * as AiError from "effect/ai/AiError";
import * as LanguageModel from "effect/ai/LanguageModel";
import * as Data from "effect/Data";
import * as Effect from "effect/Effect";
import type * as HttpClient from "effect/http/HttpClient";
import * as Layer from "effect/Layer";
import * as Option from "effect/Option";
import * as Schema from "effect/Schema";
import * as ContentText from "./content-text.ts";
import * as DetectLanguage from "./detect-language.ts";
import * as EnrichPolicy from "./enrich-policy.ts";
import * as JunkFilter from "./junk-filter.ts";

export const model = "claude-haiku-5-5";

export const maxTags = 8;

export const maxPromptTextLength = 12_000;

export const maxDescriptionSummaryLength = 300;

export const ClassificationOutput = Schema.Struct({
  tags: Schema.Array(Schema.String).annotate({
    description: "3 to 6 topic tags: lowercase English, 1 to 3 words each, most specific first",
  }),
  summary: Schema.String.annotate({
    description:
      "1 to 3 sentences on what the link is about, in the content's language. Empty when there is no text.",
  }),
  type: Link.LinkType.annotate({ description: "What kind of resource the link is" }),
  language: Schema.String.annotate({
    description: "ISO 639-1 code of the content's main language, such as en or ru",
  }),
});
export type ClassificationOutput = typeof ClassificationOutput.Type;

export interface Classification {
  readonly tags: ReadonlyArray<Tag.TagName>;
  readonly summary: Option.Option<string>;
  readonly type: Link.LinkType;
  readonly language: Option.Option<string>;
}

export interface ClassifyInput {
  readonly url: string;
  readonly title: Option.Option<string>;
  readonly content: Option.Option<ContentText.ContentText>;
}

export class ClassifyError extends Data.TaggedError("ClassifyError")<{
  readonly permanent: boolean;
  readonly cause: AiError.AiError;
}> {}

const permanentReasons: ReadonlySet<string> = new Set([
  "ContentPolicyError",
  "InvalidRequestError",
  "InvalidOutputError",
  "StructuredOutputError",
  "UnsupportedSchemaError",
]);

export const system = `You classify links saved to a personal reading list. The content is usually in
Russian or English, sometimes mixed.

Reply with:
- tags: 3 to 6 topic tags, lowercase, in English even when the content is in Russian, 1 to 3 words
  each, most specific first. Prefer established names (typescript, machine learning, economics) over
  invented ones. No tags for the type (article, video) or the language.
- summary: 1 to 3 plain sentences on what the link is about and why it may be worth reading. Write it
  in the content's main language: Russian content gets a Russian summary, English content an
  English one. No preamble such as "This article".
- type: video for videos and talks, repo for source repositories, tool for apps, services and
  libraries' home pages, article for posts, docs and papers, other for anything else.
- language: the ISO 639-1 code of the content's main language (en, ru, …).

Sometimes there is no text, or the text is only a cookie banner, a consent page or an error page.
Then classify from the URL, the title, the channel and the description, and leave the summary
empty (""). Never write about what is missing: no "could not be determined", "unavailable" or "no
content", and no placeholder tags such as unclassified, unknown topic or missing title. Give fewer
tags, or none, rather than a guessed one.`;

export const hasText = (input: ClassifyInput): boolean =>
  Option.isSome(input.content) && input.content.value.text.trim() !== "";

export const userMessage = (input: ClassifyInput): string => {
  const lines = [`URL: ${input.url}`];
  const title = input.title.pipe(
    Option.orElse(() => Option.flatMap(input.content, (content) => content.title)),
    Option.filter((value) => !JunkFilter.isSiteNameTitle(value)),
  );
  if (Option.isSome(title)) lines.push(`Title: ${title.value}`);
  if (Option.isSome(input.content)) {
    const content = input.content.value;
    if (Option.isSome(content.author)) lines.push(`Channel: ${content.author.value}`);
    if (Option.isSome(content.description)) lines.push(`Description: ${content.description.value}`);
    if (Option.isSome(content.language)) lines.push(`Detected language: ${content.language.value}`);
    if (hasText(input)) {
      lines.push(`Source: ${content.source}`);
      lines.push("", "Text:", ContentText.truncate(content.text, maxPromptTextLength));
      return lines.join("\n");
    }
  }
  lines.push("", "Text: (none; classify from the fields above and leave the summary empty)");
  return lines.join("\n");
};

const decodeTag = Schema.decodeUnknownOption(Tag.TagName);

export const normalizeTags = (tags: ReadonlyArray<string>): ReadonlyArray<Tag.TagName> => {
  const seen = new Set<string>();
  const result: Array<Tag.TagName> = [];
  for (const raw of tags) {
    const tag = decodeTag(raw.trim().toLowerCase().replace(/\s+/g, " "));
    if (Option.isNone(tag) || seen.has(tag.value) || JunkFilter.isJunkTag(tag.value)) continue;
    seen.add(tag.value);
    result.push(tag.value);
    if (result.length === maxTags) break;
  }
  return result;
};

const nonEmpty = (text: string): Option.Option<string> => {
  const trimmed = text.trim();
  return trimmed === "" ? Option.none() : Option.some(trimmed);
};

const descriptionSummary = (input: ClassifyInput): Option.Option<string> =>
  input.content.pipe(
    Option.flatMap((content) => content.description),
    Option.map((description) => description.trim().split(/\s*\n/)[0] ?? ""),
    Option.flatMap(nonEmpty),
    Option.map((line) => ContentText.truncate(line, maxDescriptionSummaryLength)),
  );

export const normalize = (output: ClassificationOutput, input: ClassifyInput): Classification => ({
  tags: normalizeTags(output.tags),
  summary: (hasText(input) ? nonEmpty(output.summary) : Option.none<string>()).pipe(
    Option.orElse(() => descriptionSummary(input)),
  ),
  type: output.type,
  language: DetectLanguage.normalizeTag(output.language),
});

export const classifyLink = (
  input: ClassifyInput,
): Effect.Effect<Classification, ClassifyError, LanguageModel.LanguageModel> =>
  Effect.gen(function* () {
    const policy = yield* EnrichPolicy.EnrichPolicy;
    const response = yield* LanguageModel.generateObject({
      objectName: "link_classification",
      prompt: [
        { role: "system", content: system },
        { role: "user", content: userMessage(input) },
      ],
      schema: ClassificationOutput,
    }).pipe(
      Effect.retry({
        schedule: policy.retrySchedule,
        times: policy.retries,
        while: (error) => error.isRetryable,
      }),
      Effect.mapError(
        (cause) => new ClassifyError({ permanent: permanentReasons.has(cause.reason._tag), cause }),
      ),
    );
    return normalize(response.value, input);
  }).pipe(Effect.withSpan("classifyLink"));

export const layerAnthropic: Layer.Layer<
  LanguageModel.LanguageModel,
  never,
  AnthropicConfig.AnthropicConfig | HttpClient.HttpClient
> = AnthropicLanguageModel.layer({
  model,
  config: { max_tokens: 1024, structuredOutputs: true },
}).pipe(
  Layer.provide(
    Layer.unwrap(
      Effect.gen(function* () {
        const { apiKey } = yield* AnthropicConfig.AnthropicConfig;
        return AnthropicClient.layer({ apiKey });
      }),
    ),
  ),
);

export const layerMissingKey: Layer.Layer<LanguageModel.LanguageModel> = Layer.effect(
  LanguageModel.LanguageModel,
)(
  LanguageModel.make({
    generateText: () =>
      Effect.fail(
        AiError.make({
          module: "ClassifyLink",
          method: "generateText",
          reason: new AiError.AuthenticationError({
            kind: "MissingKey",
            description: "ANTHROPIC_API_KEY is not configured",
          }),
        }),
      ),
    streamText: () => Effect.die(new Error("streamText is not used by the classifier")) as never,
  }),
);
