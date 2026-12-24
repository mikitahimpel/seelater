import * as Link from "@seelater/contracts-domain/link";
import type * as OpenNow from "@seelater/ext-popup/open-now";
import type * as PopupLink from "@seelater/ext-popup/popup-link";
import type * as PopupView from "@seelater/ext-popup/popup-view";
import type * as PopupActions from "@seelater/ext-popup/popup-actions";

const svg = (body: string, viewBox = "0 0 320 180"): string =>
  `data:image/svg+xml,${encodeURIComponent(
    `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${viewBox}" preserveAspectRatio="xMidYMid slice">${body}</svg>`,
  )}`;

const chart = (background: string, accent: string) =>
  svg(
    `<rect width="320" height="180" fill="${background}"/>` +
      [0, 1, 2, 3, 4, 5, 6]
        .map((index) => {
          const height = 30 + ((index * 37) % 70) + index * 6;
          return `<rect x="${28 + index * 40}" y="${156 - height}" width="24" height="${height}" rx="3" fill="#ffffff" fill-opacity="0.22"/>`;
        })
        .join("") +
      `<polyline points="28,120 68,104 108,112 148,76 188,84 228,48 292,28" fill="none" stroke="${accent}" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>`,
  );

const hills = (sky: string, hill: string) =>
  svg(
    `<rect width="320" height="180" fill="${sky}"/>` +
      `<circle cx="236" cy="62" r="26" fill="#ffffff" fill-opacity="0.85"/>` +
      `<path d="M0 180V120c50-40 90-40 140 0s110 30 180-20v80z" fill="${hill}"/>`,
  );

const favicon = svg(
  `<rect width="32" height="32" rx="7" fill="#3b5bdb"/><path d="M9 22V10h6l8 12" fill="none" stroke="#ffffff" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/>`,
  "0 0 32 32",
);

const asUrl = (value: string) => value as Link.Url;

const now = Date.now();
const minute = 60_000;

const link = (
  id: string,
  title: string,
  host: string,
  minutesAgo: number,
  imageUrl: string | null,
  tags: ReadonlyArray<string> = [],
  post: PopupLink.PopupPost | null = null,
  cover: PopupLink.PopupLink["cover"] = null,
): PopupLink.PopupLink => ({
  id: Link.LinkId.make(id),
  url: `https://${host}/${id}`,
  title,
  host,
  imageUrl,
  cover,
  tags,
  savedAt: now - minutesAgo * minute,
  enriched: true,
  status: "new",
  post,
  space: null,
});

const avatar = (fill: string, letter: string) =>
  svg(
    `<rect width="48" height="48" fill="${fill}"/><text x="24" y="31" font-family="sans-serif" font-size="22" font-weight="600" fill="#ffffff" text-anchor="middle">${letter}</text>`,
    "0 0 48 48",
  );

const post = (
  name: string,
  handle: string,
  text: string,
  avatarUrl: string,
  previewUrl: string | null = null,
  video = false,
): PopupLink.PopupPost => ({
  state: "available",
  name,
  handle,
  avatarUrl,
  verified: false,
  text,
  previewUrl,
  video,
});

const page: PopupView.Page = {
  url: "https://journal.example.com/notes/small-tools",
  title: "Small tools that earn their place on a crowded toolbar",
  host: "journal.example.com",
  favIconUrl: favicon,
  savable: true,
};

const recent = [
  link(
    "layers",
    "Composing services with layers, step by step",
    "docs.example.org",
    42,
    favicon,
    [],
    null,
    { url: asUrl(favicon), width: 640, height: 640, kind: "logo", edgeColor: "#e9eefc" },
  ),
  link(
    "post-words",
    "Rowan Example: Shipped the smallest possible version today.",
    "x.com",
    60 * 3,
    null,
    [],
    post(
      "Rowan Example",
      "rowan_example",
      "Shipped the smallest possible version today. It does one thing, and the list of what it leaves out is longer than the list of what it does.",
      avatar("#0f766e", "R"),
    ),
  ),
  link(
    "queues",
    "What a queue buys you, and what it costs",
    "example.net",
    60 * 5,
    chart("#1f2937", "#7dd3fc"),
    [],
    null,
    {
      url: asUrl(chart("#1f2937", "#7dd3fc")),
      width: 640,
      height: 360,
      kind: "card",
      edgeColor: "#1f2937",
    },
  ),
  link(
    "post-video",
    "Example Studio: A minute on how the coast walk was filmed",
    "x.com",
    60 * 30,
    null,
    [],
    post(
      "Example Studio",
      "example_studio",
      "A minute on how the coast walk was filmed, with one camera and a lot of patience.",
      avatar("#9333ea", "E"),
      hills("#0ea5e9", "#14532d"),
      true,
    ),
  ),
  link("post-gone", "Post unavailable", "x.com", 60 * 24 * 6, null, [], {
    state: "unavailable",
  }),
];

const hero = hills("#3b5bdb", "#1e2a78");

const savedPage = link(
  "small-tools",
  page.title,
  page.host,
  0,
  hero,
  ["tools", "browser", "design"],
  null,
  { url: asUrl(hero), width: 1200, height: 630, kind: "photo", edgeColor: null },
);

const connected: PopupView.Connection = {
  _tag: "Connected",
  deviceName: "Zen on the desk",
  webOrigin: "https://seelater.example.com",
};

const spaces = [
  { name: "Work", color: "blue" },
  { name: "Reading", color: "orange" },
  { name: "Home" },
] as const;

const base = { spaces: [], pageSpace: null, tabCount: 0, picks: 0, claudeAddress: null };

const browsing = {
  spaces,
  tabCount: 7,
  picks: 2,
  claudeAddress: "https://seelater.example.com/mcp",
};

const tabIcon = (fill: string) =>
  svg(`<rect width="32" height="32" rx="7" fill="${fill}"/>`, "0 0 32 32");

const openTab = (id: number, host: string, fill: string) => ({
  id,
  url: `https://${host}/${id}`,
  title: `Page ${id}`,
  host,
  favIconUrl: tabIcon(fill),
});

const openNowGroups: ReadonlyArray<OpenNow.Group> = [
  {
    key: "topic:effect",
    label: "Effect",
    tabs: [
      openTab(1, "docs.example.org", "#3b5bdb"),
      openTab(2, "www.example.org", "#0f766e"),
      openTab(3, "news.example.org", "#9333ea"),
      openTab(4, "example.org", "#b8612a"),
    ],
  },
  {
    key: "example.net",
    label: "example.net",
    tabs: [openTab(5, "example.net", "#0ea5e9"), openTab(6, "blog.example.net", "#64748b")],
  },
  {
    key: "other",
    label: "Other",
    tabs: [openTab(7, "example.com", "#14532d"), openTab(8, "example.io", "#c42b2b")],
  },
];

const savedView: PopupView.View = {
  connection: connected,
  saved: savedPage,
  recent: [savedPage, ...recent.slice(0, 4)],
  ...browsing,
  pageSpace: spaces[1],
};

const views = {
  "not-paired": {
    ...base,
    connection: { _tag: "NotPaired", rejected: false },
    saved: null,
    recent: [],
  },
  rejected: { ...base, connection: { _tag: "NotPaired", rejected: true }, saved: null, recent: [] },
  paired: { connection: connected, saved: null, recent, ...browsing, pageSpace: spaces[1] },
  loading: savedView,
  saved: savedView,
  "saved-all": savedView,
  "open-now": savedView,
  search: savedView,
  done: {
    connection: connected,
    saved: { ...savedPage, status: "done", tags: ["tools"], savedAt: now - 3 * 24 * 60 * minute },
    recent: recent.slice(0, 4),
    ...browsing,
    pageSpace: null,
  },
} satisfies Record<string, PopupView.View>;

export type State = keyof typeof views;

export const states = Object.keys(views) as ReadonlyArray<State>;

export const actions = (state: State): PopupActions.Actions => ({
  page: async () => page,
  load: () => (state === "loading" ? new Promise(() => {}) : Promise.resolve(views[state])),
  save: async () => ({
    _tag: "Saved",
    link: { ...savedPage, tags: [], imageUrl: null },
    created: true,
  }),
  setStatus: async (_id, status) => ({
    _tag: "Changed",
    link: { ...savedPage, status },
  }),
  saveAllTabs: async () => ({
    total: 7,
    urls: [],
    created: [Link.LinkId.make("a"), Link.LinkId.make("b")],
    problem: null,
  }),
  copyConnector: async () => true,
  openGuide: async () => {},
  openNow: async () => openNowGroups,
  closeGroup: async () => {},
  saveGroup: async () => ({ total: 0, urls: [], created: [], problem: null }),
  undoSaveAll: async () => true,
  searchStore: async () => recent.slice(0, 3),
  openToday: async () => {},
  undo: async () => ({ _tag: "Removed" }),
  watch: async () => {},
  catchUp: async () => {},
  openSeeLater: async () => {},
  search: async () => {},
  openLink: async () => {},
  connect: async () => {},
});
