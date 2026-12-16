import * as LinkEvent from "@seelater/contracts-domain/link-event";
import { JsonSchema, Schema } from "effect";

const jsonSchemaOptions = { onExcessProperty: "error" } as const;

const linkEventDefinitions = (): JsonSchema.Definitions => {
  const document = Schema.toJsonSchemaDocument(LinkEvent.LinkEvent, jsonSchemaOptions);
  const openApi = JsonSchema.toMultiDocumentOpenApi3_1({
    dialect: document.dialect,
    schemas: [document.schema],
    definitions: document.definitions,
  });
  return openApi.definitions;
};

export const addLinkEvent = (spec: Record<string, any>): Record<string, any> => {
  const components: Record<string, unknown> = { ...spec.components?.schemas };
  for (const [name, definition] of Object.entries(linkEventDefinitions())) {
    const existing = components[name];
    if (existing !== undefined && JSON.stringify(existing) !== JSON.stringify(definition)) {
      throw new Error(`OpenAPI component ${name} differs between the endpoints and LinkEvent`);
    }
    components[name] = definition;
  }
  return { ...spec, components: { ...spec.components, schemas: components } };
};
