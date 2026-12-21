import { DOMWrapper, enableAutoUnmount } from "@vue/test-utils";
import * as ApiTesting from "@seelater/web-api-client/testing";
import * as Effect from "effect/Effect";
import { afterEach, describe, expect, it, vi } from "vitest";
import * as Fixtures from "./fixtures.ts";
import { page } from "./page.ts";
import { mountAt, settle } from "./mount-page.ts";

enableAutoUnmount(afterEach);

const devices = [
  {
    id: "device-1",
    name: "Laptop",
    kind: "zen",
    mode: "control",
    createdAt: "2026-01-01T00:00:00.000Z",
  },
];

const video = Fixtures.link("v", {
  url: "https://www.youtube.com/watch?v=synthetic01",
  title: "A synthetic talk",
  type: "video",
  status: "seen",
  author: "Example Channel",
  imageUrl: "https://example.com/previews/talk.svg",
  sourceDeviceId: "device-1",
});

const quoted = Fixtures.quotedPost({
  id: "1700000000000000004",
  url: "https://x.com/example_quoted/status/1700000000000000004",
  author: { name: "Example Quoted", handle: "example_quoted", avatarUrl: null, verified: false },
  text: "The quoted example",
  entities: [],
  counts: null,
});

const posts: Record<string, unknown> = {
  post: Fixtures.postLink("post", { replyTo: "example_reader" }),
  photos: Fixtures.postLink("photos", {
    media: [1, 2, 3, 4].map(Fixtures.photo),
  }),
  video: Fixtures.postLink("video", { media: [Fixtures.video] }),
  quote: Fixtures.postLink("quote", { quoted }),
  long: {
    ...Fixtures.postLink("long", { long: true }),
    summary: "A written summary of the long post.",
  },
  "gone-post": Fixtures.link("gone-post", {
    url: "https://x.com/example_writer/status/1700000000000000009",
    title: null,
    summary: null,
    type: null,
    post: {
      state: "unavailable",
      id: "1700000000000000009",
      url: "https://x.com/example_writer/status/1700000000000000009",
    },
  }),
};

describe("link details page", () => {
  const routes: ApiTesting.Routes = {
    "GET /links/:id": (_, { id = "" }) =>
      id === "a"
        ? ApiTesting.json(
            Fixtures.link("a", {
              tags: ["economics", "video"],
              canonicalUrl: "https://example.com/articles/a-canonical",
            }),
          )
        : id === "v"
          ? ApiTesting.json(video)
          : id === "v-bare"
            ? ApiTesting.json({ ...video, id: "v-bare", imageUrl: null })
            : id === "short"
              ? ApiTesting.json({
                  ...video,
                  id: "short",
                  url: "https://www.youtube.com/shorts/synthetic01",
                })
              : id === "bare"
                ? ApiTesting.json(Fixtures.link("bare", { summary: null, tags: [], type: null }))
                : id in posts
                  ? ApiTesting.json(posts[id])
                  : ApiTesting.json({ _tag: "NotFound", resource: "link", id }, 404),
    "GET /links": () => Fixtures.page([]),
    "GET /devices": () => ApiTesting.json(devices),
    "DELETE /links/:id": () => new Response(null, { status: 204 }),
    "PATCH /links/:id": (_, { id = "" }) => ApiTesting.json(Fixtures.link(id, { status: "seen" })),
  };

  const recording = (
    bodies: Array<unknown>,
    answer: Record<string, unknown> = {},
  ): ApiTesting.Routes => ({
    ...routes,
    "PATCH /links/:id": (request, { id = "" }) =>
      Fixtures.body(request).pipe(
        Effect.map((body) => {
          bodies.push(body);
          return ApiTesting.json(Fixtures.link(id, { ...answer, ...(body as object) }));
        }),
      ),
  });

  it("shows the link: title, summary, tags as filters, type and status apart", async () => {
    const { wrapper } = await mountAt("/links/a", routes);

    expect(wrapper.find("h1").text()).toBe("Example article a");
    expect(wrapper.find("[data-slot=link-summary]").text()).toBe("A summary of article a.");
    expect(wrapper.find("[data-slot=link-kind]").text()).toBe("Article · New");
    const tags = wrapper.findAll("[data-slot=tag-chip]");
    expect(tags.map((tag) => tag.text())).toEqual(["#economics", "#video"]);
    expect(tags[0]!.attributes("href")).toBe("/links?tag=economics");
    expect(wrapper.find("[data-slot=media-hero]").attributes("data-empty")).toBe("");
    expect(wrapper.find("[data-slot=media-hero-play]").exists()).toBe(false);
  });

  it("shows a YouTube video's own thumbnail when the link has no image", async () => {
    const { wrapper } = await mountAt("/links/v-bare", routes);

    const hero = wrapper.find("[data-slot=media-hero]");
    expect(hero.find("img").attributes("src")).toBe(
      "https://i.ytimg.com/vi/synthetic01/hqdefault.jpg",
    );
    expect(hero.attributes("data-empty")).toBeUndefined();
  });

  it("opens the link in a new tab from the primary button", async () => {
    const { wrapper } = await mountAt("/links/a", routes);

    const open = wrapper.find("[data-action=open]");
    expect(open.attributes("href")).toBe("https://www.example.com/articles/a");
    expect(open.attributes("target")).toBe("_blank");
    expect(open.attributes("rel")).toBe("noopener noreferrer");
  });

  it("puts host, channel, age and device on one meta line", async () => {
    const { wrapper } = await mountAt("/links/v", routes);

    const meta = wrapper.find("[data-slot=meta-line]");
    expect(meta.findAll(":scope > *").map((item) => item.text())).toEqual([
      "youtube.com",
      "Example Channel",
      expect.stringMatching(/^saved \d+(mo|y) ago$/),
      "Laptop",
    ]);
  });

  it("loads the YouTube player only when play is pressed", async () => {
    const { wrapper } = await mountAt("/links/v", routes);

    expect(wrapper.find("iframe").exists()).toBe(false);
    expect(wrapper.find("[data-slot=media-hero] img").attributes("src")).toBe(
      "https://example.com/previews/talk.svg",
    );
    await wrapper.find("[data-slot=media-hero-play]").trigger("click");

    expect(wrapper.find("iframe").attributes("src")).toBe(
      "https://www.youtube-nocookie.com/embed/synthetic01?autoplay=1",
    );
    expect(wrapper.find("[data-slot=media-hero] img").exists()).toBe(false);
  });

  it("gives a YouTube Short a vertical player in a box no taller than the screen allows", async () => {
    const { wrapper } = await mountAt("/links/short", routes);

    const hero = wrapper.find("[data-slot=media-hero]");
    expect(hero.attributes("style")).toContain("aspect-ratio: 0.5625");
    expect(hero.attributes("style")).toContain("max-height: min(70vh, 640px)");
    expect(hero.find("[data-slot=media-fit]").attributes("data-fit")).toBe("contain");
    await hero.find("[data-slot=media-hero-play]").trigger("click");
    expect(hero.find("[data-slot=media-fit-frame] [data-slot=media-hero-player]").exists()).toBe(
      true,
    );
    const usual = await mountAt("/links/v", routes);
    expect(usual.wrapper.find("[data-slot=media-hero]").attributes("style")).toContain(
      "aspect-ratio: 1.77",
    );
  });

  it("leaves out what the link doesn't have", async () => {
    const { wrapper } = await mountAt("/links/bare", routes);

    expect(wrapper.find("[data-slot=link-summary]").exists()).toBe(false);
    expect(wrapper.find("[data-slot=tag-chip]").exists()).toBe(false);
    expect(wrapper.find("[data-slot=link-kind]").text()).toBe("New");
    expect(wrapper.find("[data-slot=link-canonical-url]").exists()).toBe(false);
  });

  it("keeps the dates and URLs under Details, each URL with a copy button", async () => {
    const { wrapper } = await mountAt("/links/a", routes);

    const details = wrapper.find("[data-slot=disclosure]");
    expect(details.attributes("open")).toBeUndefined();
    expect(details.find("[data-slot=link-canonical-url]").text()).toBe(
      "https://example.com/articles/a-canonical",
    );
    const copy = details.find("[data-slot=link-url] [data-action=copy]");
    expect(copy.attributes("aria-label")).toBe("Copy URL");
    await copy.trigger("click");
    await settle();
    expect(copy.attributes("data-state")).toBe("copied");
  });

  it("marks a new link seen when its page opens, once, with no button for it", async () => {
    const bodies: Array<unknown> = [];
    const { wrapper } = await mountAt("/links/a", recording(bodies, { status: "new" }));
    await settle();

    expect(bodies).toEqual([{ status: "seen" }]);
    expect(wrapper.find("[data-action=seen]").exists()).toBe(false);
  });

  it("leaves a link that is not new as it is", async () => {
    const bodies: Array<unknown> = [];
    await mountAt("/links/v", recording(bodies));
    await settle();

    expect(bodies).toEqual([]);
  });

  it.each(["d"])("%s marks the link done, with Undo in a toast", async (key) => {
    const bodies: Array<unknown> = [];
    const { wrapper, press } = await mountAt("/links/v", recording(bodies));

    const done = wrapper.find("[data-slot=action-bar] [data-action=done]");
    expect(done.text()).toContain("Done");
    expect(done.attributes("aria-keyshortcuts")).toBe("D");
    expect(await press(key)).toBe(true);
    await settle();
    expect(bodies).toEqual([{ status: "done" }]);

    const toast = new DOMWrapper(wrapper.element.ownerDocument.body).find("[data-slot=toast]");
    expect(toast.text()).toContain("Marked done");
    await toast
      .findAll("button")
      .find((button) => button.text() === "Undo")
      ?.trigger("click");
    await settle();
    expect(bodies).toEqual([{ status: "done" }, { status: "seen" }]);
  });

  it("offers Done as the one status action, and Not done on a done link", async () => {
    const bodies: Array<unknown> = [];
    let status = "seen";
    const { wrapper, press } = await mountAt("/links/v", {
      ...recording(bodies),
      "GET /links/:id": () => ApiTesting.json({ ...video, status }),
      "PATCH /links/:id": (request) =>
        Fixtures.body(request).pipe(
          Effect.map((body) => {
            bodies.push(body);
            status = (body as { status: string }).status;
            return ApiTesting.json({ ...video, status });
          }),
        ),
    });
    const actions = wrapper.findAll("[data-slot=action-bar] [data-action]");
    expect(actions.map((action) => action.attributes("data-action"))).toEqual(["done", "more"]);

    await press("d");
    await settle();
    const done = wrapper.find("[data-slot=action-bar] [data-action=done]");
    expect(done.text()).toContain("Not done");
    await press("d");
    await settle();
    expect(bodies).toEqual([{ status: "done" }, { status: "seen" }]);
    expect(wrapper.find("[data-slot=action-bar] [data-action=done]").text()).toContain("Done");
  });

  it("e opens the edit dialog and saves a new title and tags", async () => {
    const bodies: Array<unknown> = [];
    const { wrapper, press } = await mountAt(
      "/links/a",
      recording(bodies, { tags: ["economics", "video"] }),
    );
    await settle();
    bodies.length = 0;

    await press("e");
    const body = page(wrapper);
    expect(body.find("[data-slot=edit-link]").exists()).toBe(true);
    const fields = body.findAll("input");
    await fields[0]!.setValue("A better title");
    await fields[1]!.setValue("#economics, reading");
    await body.find("[data-action=save-edit]").trigger("click");
    await settle();

    expect(bodies).toEqual([{ title: "A better title", tags: ["economics", "reading"] }]);
    expect(page(wrapper).find("[data-slot=edit-link]").exists()).toBe(false);
  });

  it("keeps Save off until something changed and while a tag is not valid", async () => {
    const { wrapper, press } = await mountAt("/links/a", routes);
    await press("e");
    const body = page(wrapper);
    const save = () => body.find("[data-action=save-edit]").attributes("disabled");
    expect(save()).toBeDefined();
    const fields = body.findAll("input");
    await fields[1]!.setValue(`economics, ${"x".repeat(65)}`);
    expect(body.find("[data-slot=edit-invalid]").exists()).toBe(true);
    expect(save()).toBeDefined();
    await fields[1]!.setValue("economics, reading");
    expect(save()).toBeUndefined();
  });

  it("s shares the link, and copies it with a toast when the browser cannot share", async () => {
    const { wrapper, press } = await mountAt("/links/a", routes);

    await press("s");
    await settle();
    const toast = page(wrapper).find("[data-slot=toast]");
    expect(toast.text()).toContain("Link copied");
  });

  it("o opens the link the way the primary button does", async () => {
    const { wrapper, press } = await mountAt("/links/a", routes);
    const clicked = vi.fn((event: Event) => event.preventDefault());
    wrapper.element.ownerDocument.addEventListener("click", clicked);

    await press("o");
    wrapper.element.ownerDocument.removeEventListener("click", clicked);
    expect(clicked).toHaveBeenCalledOnce();
    expect((clicked.mock.calls[0]![0].target as HTMLElement).dataset["action"]).toBe("open");
  });

  it("sends the link to a device in control mode from the menu", async () => {
    const commands: Array<unknown> = [];
    const { wrapper } = await mountAt("/links/a", {
      ...routes,
      "GET /devices": () =>
        ApiTesting.json([
          ...devices,
          { ...devices[0], id: "device-2", name: "Phone", kind: "ios" },
          { ...devices[0], id: "device-3", name: "Viewer", mode: "view" },
        ]),
      "POST /devices/:id/commands": (request, { id = "" }) =>
        Fixtures.body(request).pipe(
          Effect.map((body) => {
            commands.push({ id, body });
            return ApiTesting.json(
              {
                id: "command-1",
                deviceId: id,
                payload: body,
                status: "pending",
                createdAt: "2026-01-01T00:00:00.000Z",
                completedAt: null,
              },
              201,
            );
          }),
        ),
    });

    await wrapper.find("[data-action=more]").trigger("keydown", { key: "Enter" });
    const body = page(wrapper);
    const targets = body.findAll("[data-action=open-on]");
    expect(targets.map((target) => target.text())).toEqual(["Laptop"]);
    await targets[0]!.trigger("click");
    await settle();

    expect(commands).toEqual([
      {
        id: "device-1",
        body: { kind: "open-url", url: "https://www.example.com/articles/a" },
      },
    ]);
    expect(wrapper.text()).toContain("Sent to Laptop.");
  });

  it("lists what the search finds as more like this, without the link itself", async () => {
    const queries: Array<Record<string, string>> = [];
    const { wrapper } = await mountAt("/links/a", {
      ...routes,
      "GET /search": (request) => {
        queries.push(Fixtures.query(request));
        return ApiTesting.json({
          hits: [
            { link: Fixtures.link("a"), score: 0.9 },
            ...["b", "c", "d", "e", "f"].map((id) => ({ link: Fixtures.link(id), score: 0.5 })),
          ],
        });
      },
    });
    await settle();

    expect(new Set(queries.map((query) => JSON.stringify(query)))).toEqual(
      new Set([JSON.stringify({ q: "Example article a", mode: "semantic" })]),
    );
    const rows = wrapper.findAll("[data-slot=similar-link]");
    expect(rows.map((row) => row.find("a").attributes("href"))).toEqual([
      "/links/b",
      "/links/c",
      "/links/d",
      "/links/e",
    ]);
  });

  it("shows no more like this when nothing is similar", async () => {
    const { wrapper } = await mountAt("/links/a", {
      ...routes,
      "GET /search": () => ApiTesting.json({ hits: [{ link: Fixtures.link("a"), score: 1 }] }),
    });
    await settle();
    expect(wrapper.find("[data-slot=similar-links]").exists()).toBe(false);
  });

  it("links back to the Inbox when opened directly", async () => {
    const { wrapper } = await mountAt("/links/a", routes);

    const back = wrapper.find("[data-action=back]");
    expect(back.text()).toBe("Inbox");
    expect(back.attributes("href")).toBe("/links");
  });

  it("says when the link doesn't exist", async () => {
    const { wrapper } = await mountAt("/links/gone", routes);

    expect(wrapper.find("[data-slot=empty-state]").text()).toContain("Link not found");
  });

  it("asks before deleting, then goes back to the feed", async () => {
    const { wrapper, router } = await mountAt("/links/a", routes);

    await wrapper.find("[data-action=delete]").trigger("click");
    await settle();
    expect(router.currentRoute.value.name).toBe("link-details");
    await new DOMWrapper(wrapper.element.ownerDocument.body)
      .find("[data-action=confirm-delete]")
      .trigger("click");
    await vi.waitFor(() => expect(router.currentRoute.value.name).toBe("links"));
  });

  describe("a post on X", () => {
    it("shows the post as a card: author, date, words with their links, and quiet counts", async () => {
      const { wrapper } = await mountAt("/links/post", routes);
      const card = wrapper.find("[data-slot=post]");

      expect(card.find("[data-slot=post-author-name]").text()).toBe("Example Writer");
      expect(card.find("[data-slot=post-author-handle]").text()).toBe("@example_writer");
      expect(card.find("[data-slot=post-verified]").exists()).toBe(true);
      expect(card.find("[data-slot=post-byline] a").attributes("href")).toBe(
        "https://x.com/example_writer",
      );
      expect(card.find("[data-slot=post-day]").text()).toBe("Jan 2, 2026");
      expect(card.find("[data-slot=post-reply-to]").text()).toBe("Replying to @example_reader");
      const picture = card.find("[data-slot=avatar] img");
      expect(picture.attributes("referrerpolicy")).toBe("no-referrer");
      expect(picture.attributes("loading")).toBe("lazy");

      const words = card.find("[data-slot=post-text]");
      expect(words.text()).toBe(
        "An example post about tiny parsers,\nsee example.com/parsers by @example_reader #parsing",
      );
      const entities = words.findAll("[data-slot=post-entity]");
      expect(entities.map((entity) => [entity.text(), entity.attributes("href")])).toEqual([
        ["example.com/parsers", "https://example.com/parsers?from=post"],
        ["@example_reader", "https://x.com/example_reader"],
        ["#parsing", "https://x.com/hashtag/parsing"],
      ]);
      for (const entity of entities) {
        expect(entity.attributes("target")).toBe("_blank");
        expect(entity.attributes("rel")).toBe("noopener noreferrer");
      }
      expect(card.find("[data-slot=post-facts]").text()).toMatch(
        /· Jan 2, 2026.*56 replies.*1\.2K likes$/,
      );

      expect(wrapper.find("[data-slot=media-hero]").exists()).toBe(false);
      expect(wrapper.find("h1").classes()).toContain("sr-only");
      expect(wrapper.find("[data-slot=link-kind]").text()).toBe("Post · New");
      expect(wrapper.find("[data-slot=link-summary]").exists()).toBe(false);
    });

    it("opens the post on X as the primary action, and copies its text", async () => {
      const { wrapper } = await mountAt("/links/post", routes);
      const open = wrapper.find("[data-action=open]");
      expect(open.text()).toBe("Open on X");
      expect(open.attributes("href")).toBe(
        "https://x.com/example_writer/status/1700000000000000001",
      );

      const copy = wrapper.find("[data-action=copy]");
      expect(copy.text()).toBe("Copy text");
      await copy.trigger("click");
      await settle();
      expect(copy.text()).toBe("Copied");
      expect(copy.attributes("data-state")).toBe("copied");
    });

    it("shows up to four photos as a grid, and opens one large", async () => {
      const { wrapper } = await mountAt("/links/photos", routes);
      const grid = wrapper.find("[data-slot=post-media]");
      expect(grid.attributes("data-count")).toBe("4");
      const photos = grid.findAll("[data-slot=post-photo]");
      expect(photos.map((photo) => photo.attributes("aria-label"))).toEqual([
        "Open photo 1 of 4",
        "Open photo 2 of 4",
        "Open photo 3 of 4",
        "Open photo 4 of 4",
      ]);
      const image = photos[1]!.find("img");
      expect(image.attributes("src")).toBe(
        "https://pbs.twimg.com/media/Synthetic2.jpg?name=medium",
      );
      expect(image.attributes("referrerpolicy")).toBe("no-referrer");
      expect(image.attributes("loading")).toBe("lazy");

      await photos[1]!.trigger("click");
      await settle();
      const page = new DOMWrapper(wrapper.element.ownerDocument.body);
      const large = page.find("[data-slot=post-lightbox-photo]");
      expect(large.attributes("src")).toBe("https://pbs.twimg.com/media/Synthetic2.jpg?name=large");
      expect(large.attributes("referrerpolicy")).toBe("no-referrer");
      expect(page.find("[data-slot=post-lightbox-count]").text()).toBe("2 / 4");

      await page.find("[data-slot=post-lightbox-next]").trigger("click");
      expect(page.find("[data-slot=post-lightbox-photo]").attributes("src")).toContain(
        "Synthetic3",
      );
      await page.find("[data-slot=post-lightbox-close]").trigger("click");
      await settle();
      expect(page.find("[data-slot=post-lightbox-photo]").exists()).toBe(false);
    });

    it("plays a video in place, and loads nothing of it before the press", async () => {
      const { wrapper } = await mountAt("/links/video", routes);
      const video = wrapper.find("[data-slot=post-video]");
      expect(video.find("iframe").exists()).toBe(false);
      const poster = video.find("img");
      expect(poster.attributes("src")).toBe(Fixtures.video.posterUrl);
      expect(poster.attributes("referrerpolicy")).toBe("no-referrer");

      await video.find("[data-slot=post-video-play]").trigger("click");
      const player = video.find("[data-slot=post-video-player]");
      expect(player.attributes("srcdoc")).toContain('<meta name="referrer" content="no-referrer">');
      expect(player.attributes("srcdoc")).toContain(
        'src="https://video.twimg.com/ext_tw_video/1700000000000000002/pu/vid/1280x720/c.mp4?tag=12"',
      );
      expect(video.find("[data-slot=post-video-play]").exists()).toBe(false);
    });

    it("nests the quoted post as a card of its own", async () => {
      const { wrapper } = await mountAt("/links/quote", routes);
      const nested = wrapper.find("[data-slot=post] [data-slot=post-quoted]");
      expect(nested.attributes("data-nested")).toBe("");
      expect(nested.find("[data-slot=post-author-name]").text()).toBe("Example Quoted");
      expect(nested.find("[data-slot=post-author-handle]").text()).toBe("@example_quoted");
      expect(nested.find("[data-slot=post-text]").text()).toBe("The quoted example");
      expect(nested.find("[data-slot=post-byline] a").attributes("href")).toBe(
        "https://x.com/example_quoted/status/1700000000000000004",
      );
    });

    it("says a long post is only its beginning, and shows its written summary", async () => {
      const { wrapper } = await mountAt("/links/long", routes);
      expect(wrapper.find("[data-slot=post-long]").text()).toContain("this is its beginning");
      expect(wrapper.find("[data-slot=link-summary]").text()).toBe(
        "A written summary of the long post.",
      );
    });

    it("says a post is unavailable, and keeps its URL and its actions", async () => {
      const { wrapper } = await mountAt("/links/gone-post", routes);
      const card = wrapper.find("[data-slot=post-unavailable]");
      expect(card.text()).toContain("Post unavailable");
      expect(card.text()).toContain("The link is kept.");
      expect(wrapper.find("[data-slot=post]").exists()).toBe(false);
      expect(wrapper.find("h1").text()).toBe("Post unavailable");
      expect(wrapper.find("[data-slot=link-kind]").text()).toBe("Post · New");
      const open = wrapper.find("[data-action=open]");
      expect(open.text()).toBe("Open on X");
      expect(open.attributes("href")).toBe(
        "https://x.com/example_writer/status/1700000000000000009",
      );
      expect(wrapper.find("[data-action=copy][data-state]").text()).not.toBe("Copy text");
      expect(wrapper.find("[data-slot=link-url]").text()).toContain(
        "https://x.com/example_writer/status/1700000000000000009",
      );
    });
  });
});
