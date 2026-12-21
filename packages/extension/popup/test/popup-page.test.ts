// @vitest-environment happy-dom
import type * as Space from "@seelater/contracts-domain/space";
import * as Link from "@seelater/contracts-domain/link";
import type * as OpenNow from "../src/open-now.ts";
import type * as PopupLink from "../src/popup-link.ts";
import type * as PopupView from "../src/popup-view.ts";
import { enableAutoUnmount, flushPromises, mount } from "@vue/test-utils";
import { afterEach, describe, expect, it, vi } from "vitest";
import type * as PopupActions from "../src/popup-actions.ts";
import PopupPage from "../src/popup-page.vue";

enableAutoUnmount(afterEach);

const page: PopupView.Page = {
  url: "https://example.com/a",
  title: "A",
  host: "example.com",
  favIconUrl: null,
  savable: true,
};

const link: PopupLink.PopupLink = {
  id: Link.LinkId.make("link-a"),
  url: "https://example.com/a",
  title: page.title,
  host: page.host,
  imageUrl: null,
  cover: null,
  tags: ["reading"],
  savedAt: Date.now(),
  enriched: true,
  status: "new",
  post: null,
  space: null,
};

const connection: PopupView.Connection = {
  _tag: "Connected",
  deviceName: "Test browser",
  webOrigin: "https://seelater.example.com",
};

const mountPopup = async (options: {
  saved: PopupLink.PopupLink | null;
  created?: boolean;
  recent?: ReadonlyArray<PopupLink.PopupLink>;
  connection?: PopupView.Connection;
  spaces?: ReadonlyArray<Space.Space>;
  tabCount?: number;
  groups?: ReadonlyArray<OpenNow.Group>;
  picks?: number;
  claudeAddress?: string | null;
}) => {
  const actions = {
    page: vi.fn(async () => page),
    load: vi.fn(async () => ({
      connection: options.connection ?? connection,
      saved: options.saved,
      recent: options.recent ?? (options.saved === null ? [] : [options.saved]),
      spaces: options.spaces ?? [],
      pageSpace: null,
      tabCount: options.tabCount ?? 0,
      picks: options.picks ?? 0,
      claudeAddress: options.claudeAddress ?? null,
    })),
    save: vi.fn(async () => ({
      _tag: "Saved" as const,
      link,
      created: options.created ?? true,
    })),
    setStatus: vi.fn(async (_id: Link.LinkId, status: Link.LinkStatus) => ({
      _tag: "Changed" as const,
      link: { ...(options.saved ?? link), status },
    })),
    saveAllTabs: vi.fn(async () => ({
      total: 3,
      urls: [],
      created: [Link.LinkId.make("n1"), Link.LinkId.make("n2")],
      problem: null,
    })),
    undoSaveAll: vi.fn(async () => true),
    searchStore: vi.fn(async () => [{ ...link, id: Link.LinkId.make("hit"), title: "A hit" }]),
    openToday: vi.fn(async () => {}),
    copyConnector: vi.fn(async () => true),
    openGuide: vi.fn(async () => {}),
    openNow: vi.fn(async () => options.groups ?? []),
    closeGroup: vi.fn(async () => {}),
    saveGroup: vi.fn(async () => ({
      total: 2,
      urls: ["https://a.example.com/1"],
      created: [],
      problem: null,
    })),
    undo: vi.fn(async () => ({ _tag: "Removed" as const })),
    watch: vi.fn(async () => {}),
    catchUp: vi.fn(async () => {}),
    openSeeLater: vi.fn(async () => {}),
    search: vi.fn(async () => {}),
    openLink: vi.fn(async () => {}),
    connect: vi.fn(async () => {}),
  } satisfies PopupActions.Actions;
  const wrapper = mount(PopupPage, { props: { actions }, attachTo: "body" });
  await flushPromises();
  const focused = () => wrapper.element.ownerDocument.activeElement;
  const pressEnter = async () => {
    const element = focused();
    if (element instanceof HTMLButtonElement) element.click();
    await flushPromises();
  };
  const field = () => wrapper.find("input[type=search]").element;
  return { wrapper, actions, focused, pressEnter, field };
};

describe("popup page", () => {
  it("focuses Save on a new page, and the search field once the page is saved", async () => {
    const { wrapper, actions, focused, pressEnter, field } = await mountPopup({ saved: null });
    expect(focused()?.textContent?.trim()).toBe("Save");

    await pressEnter();
    expect(actions.save).toHaveBeenCalledTimes(1);
    expect(wrapper.find("button[name=undo]").exists()).toBe(true);
    expect(focused()).toBe(field());

    await pressEnter();
    await pressEnter();
    expect(actions.save).toHaveBeenCalledTimes(1);
    expect(actions.undo).not.toHaveBeenCalled();
  });

  it("says Not connected when SeeLater rejects the token, with a one-click Reconnect (#224)", async () => {
    const { wrapper, actions } = await mountPopup({
      saved: null,
      connection: { _tag: "NotPaired", rejected: true },
    });
    expect(wrapper.text()).toContain("Not connected");
    expect(wrapper.text()).toContain("SeeLater no longer accepts this browser");
    const reconnect = wrapper.findAll("button").find((button) => button.text() === "Reconnect");
    await reconnect!.trigger("click");
    expect(actions.connect).toHaveBeenCalledOnce();
  });

  it("does not let a held Enter run on into the search", async () => {
    const { actions, field } = await mountPopup({ saved: link });
    const held = new KeyboardEvent("keydown", { key: "Enter", repeat: true, cancelable: true });
    field().dispatchEvent(held);
    expect(held.defaultPrevented).toBe(true);
    const pressed = new KeyboardEvent("keydown", { key: "Enter", cancelable: true });
    field().dispatchEvent(pressed);
    expect(pressed.defaultPrevented).toBe(false);
    expect(actions.search).not.toHaveBeenCalled();
  });

  it("undoes a link this popup just created with one click", async () => {
    const { wrapper, actions, focused } = await mountPopup({ saved: null, created: true });
    await wrapper.find("button.grow").trigger("click");
    await flushPromises();

    await wrapper.find("button[name=undo]").trigger("click");
    await flushPromises();
    expect(actions.undo).toHaveBeenCalledExactlyOnceWith(link.id);
    expect(wrapper.find("button[name=undo]").exists()).toBe(false);
    expect(focused()?.textContent?.trim()).toBe("Save");
  });

  it("never focuses Remove on a page saved earlier, and asks before deleting it", async () => {
    const { wrapper, actions, focused, pressEnter, field } = await mountPopup({ saved: link });
    expect(focused()).toBe(field());
    expect(wrapper.find("button[name=undo]").exists()).toBe(false);
    await pressEnter();
    expect(actions.undo).not.toHaveBeenCalled();

    await wrapper.find("button[name=remove]").trigger("click");
    expect(actions.undo).not.toHaveBeenCalled();
    expect(wrapper.text()).toContain("Remove from SeeLater?");
    expect(focused()?.textContent?.trim()).toBe("Keep");
    await pressEnter();
    expect(actions.undo).not.toHaveBeenCalled();
    expect(wrapper.find("button[name=remove]").exists()).toBe(true);
    expect(focused()).toBe(field());

    await wrapper.find("button[name=remove]").trigger("click");
    await wrapper.find("button[name=confirm-remove]").trigger("click");
    await flushPromises();
    expect(actions.undo).toHaveBeenCalledExactlyOnceWith(link.id);
    expect(wrapper.text()).not.toContain("Saved");
  });

  it("asks as well when Save found the page in SeeLater already", async () => {
    const { wrapper, actions } = await mountPopup({ saved: null, created: false });
    await wrapper.find("button.grow").trigger("click");
    await flushPromises();
    expect(wrapper.find("button[name=undo]").exists()).toBe(false);
    await wrapper.find("button[name=remove]").trigger("click");
    expect(actions.undo).not.toHaveBeenCalled();
    expect(wrapper.find("button[name=confirm-remove]").exists()).toBe(true);
  });

  it("marks a saved page Done and Reopen puts it back, in place", async () => {
    const { wrapper, actions } = await mountPopup({ saved: link });
    expect(wrapper.text()).toContain("Saved");
    await wrapper.find("button[name=done]").trigger("click");
    await flushPromises();
    expect(actions.setStatus).toHaveBeenCalledExactlyOnceWith(link.id, "done");
    expect(wrapper.text()).toContain("Done");
    expect(wrapper.find("button[name=reopen]").exists()).toBe(true);
    await wrapper.find("button[name=reopen]").trigger("click");
    await flushPromises();
    expect(actions.setStatus).toHaveBeenLastCalledWith(link.id, "seen");
    expect(wrapper.find("button[name=done]").exists()).toBe(true);
  });

  it("saves into the space picked beside Save", async () => {
    const work = { name: "Work" };
    const { wrapper, actions } = await mountPopup({
      saved: null,
      spaces: [work, { name: "Home" }],
    });
    await wrapper.find("select[name=space]").setValue("Work");
    await wrapper.find("button.grow").trigger("click");
    await flushPromises();
    expect(actions.save).toHaveBeenCalledExactlyOnceWith(work);
  });

  it("offers no space picker when there are no spaces", async () => {
    const { wrapper } = await mountPopup({ saved: null });
    expect(wrapper.find("select[name=space]").exists()).toBe(false);
  });

  it("saves every tab and undoes exactly the links that save created", async () => {
    const { wrapper, actions } = await mountPopup({ saved: link, tabCount: 3 });
    await wrapper.find("button[name=save-all]").trigger("click");
    await flushPromises();
    expect(wrapper.text()).toContain("Saved 3 tabs");
    await wrapper.find("button[name=undo-all]").trigger("click");
    await flushPromises();
    expect(actions.undoSaveAll).toHaveBeenCalledExactlyOnceWith(["n1", "n2"]);
    expect(wrapper.find("button[name=save-all]").exists()).toBe(true);
  });

  it("offers Save all tabs only when the window has more than one", async () => {
    const { wrapper } = await mountPopup({ saved: link, tabCount: 1 });
    expect(wrapper.find("button[name=save-all]").exists()).toBe(false);
  });

  it("shows the Today line only when there are picks, and opens it", async () => {
    const none = await mountPopup({ saved: link });
    expect(none.wrapper.find("button[name=today]").exists()).toBe(false);
    const some = await mountPopup({ saved: link, picks: 2 });
    expect(some.wrapper.find("button[name=today]").text()).toContain("2 picks today");
    await some.wrapper.find("button[name=today]").trigger("click");
    expect(some.actions.openToday).toHaveBeenCalledWith("https://seelater.example.com");
  });

  it("searches the store as you type and lists the hits", async () => {
    vi.useFakeTimers();
    try {
      const { wrapper, actions } = await mountPopup({ saved: link });
      await wrapper.find("input[type=search]").setValue("hit");
      await vi.advanceTimersByTimeAsync(300);
      await flushPromises();
      expect(actions.searchStore).toHaveBeenCalledExactlyOnceWith("hit");
      expect(wrapper.find("#recent-title").text()).toBe("Results");
      expect(wrapper.find(".recent").text()).toContain("A hit");
    } finally {
      vi.useRealTimers();
    }
  });

  it("lists this browser's tabs in groups and closes one only after asking", async () => {
    const groups: ReadonlyArray<OpenNow.Group> = [
      {
        key: "example.org",
        label: "example.org",
        tabs: [
          {
            id: 1,
            url: "https://docs.example.org/1",
            title: "One",
            host: "docs.example.org",
            favIconUrl: null,
          },
          {
            id: 2,
            url: "https://www.example.org/2",
            title: "Two",
            host: "www.example.org",
            favIconUrl: null,
          },
        ],
      },
    ];
    const { wrapper, actions } = await mountPopup({ saved: link, groups });
    await wrapper.find("button[name=show-open]").trigger("click");
    expect(wrapper.find("#tabs-title").text()).toBe("Open now");
    expect(wrapper.text()).toContain("2 tabs");

    await wrapper.find("button[name=close-group]").trigger("click");
    expect(actions.closeGroup).not.toHaveBeenCalled();
    await wrapper.find("button[name=confirm-close-group]").trigger("click");
    await flushPromises();
    expect(actions.closeGroup).toHaveBeenCalledExactlyOnceWith([1, 2]);

    await wrapper.find("button[name=save-group]").trigger("click");
    await flushPromises();
    expect(actions.saveGroup).toHaveBeenCalledExactlyOnceWith([1, 2]);
  });

  it("offers the connector address once, copies it, and drops the row", async () => {
    vi.useFakeTimers();
    try {
      const address = "https://seelater.example.com/mcp";
      const { wrapper, actions } = await mountPopup({ saved: link, claudeAddress: address });
      expect(wrapper.find(".claude").text()).toContain(address);
      await wrapper.find("button[name=copy-connector]").trigger("click");
      await flushPromises();
      expect(actions.copyConnector).toHaveBeenCalledExactlyOnceWith(address);
      expect(wrapper.find(".claude").text()).toContain("Copied");
      await vi.advanceTimersByTimeAsync(2000);
      expect(wrapper.find(".claude").exists()).toBe(false);
    } finally {
      vi.useRealTimers();
    }
  });

  it("opens the guide from the Claude row", async () => {
    const { wrapper, actions } = await mountPopup({ saved: link, claudeAddress: "x" });
    await wrapper.find("button[name=guide]").trigger("click");
    expect(actions.openGuide).toHaveBeenCalledWith("https://seelater.example.com");
  });

  it("shows no Claude row without an address", async () => {
    const { wrapper } = await mountPopup({ saved: link });
    expect(wrapper.find(".claude").exists()).toBe(false);
  });

  it("shows a post on X in a post's order, and one that could not be read as unavailable", async () => {
    const post: PopupLink.PopupLink = {
      ...link,
      id: Link.LinkId.make("post"),
      url: "https://x.com/ada_example/status/1",
      title: "Ada Example: Words of the post",
      host: "x.com",
      post: {
        state: "available",
        name: "Ada Example",
        handle: "ada_example",
        avatarUrl: "https://images.example.com/ada.jpg",
        verified: true,
        text: "Words of the post",
        previewUrl: "https://images.example.com/photo.jpg",
        video: false,
      },
    };
    const gone: PopupLink.PopupLink = {
      ...link,
      id: Link.LinkId.make("gone"),
      url: "https://x.com/i/status/2",
      title: "Ben Example: an old post",
      host: "x.com",
      post: { state: "unavailable" },
    };
    const untitled: PopupLink.PopupLink = {
      ...gone,
      id: Link.LinkId.make("untitled"),
      title: "Post unavailable",
    };
    const { wrapper } = await mountPopup({ saved: null, recent: [post, gone, untitled] });
    const [row, other, last] = wrapper.findAll(".recent a");
    expect(row!.find(".byline").text()).toContain("Ada Example");
    expect(row!.find(".byline").text()).toContain("@ada_example");
    expect(row!.find(".post-text").text()).toBe("Words of the post");
    expect(row!.find(".row-title").exists()).toBe(false);
    const text = row!.text();
    expect(text.indexOf("@ada_example")).toBeLessThan(text.indexOf("Words of the post"));
    for (const image of row!.findAll("img")) {
      expect(image.attributes("loading")).toBe("lazy");
      expect(image.attributes("referrerpolicy")).toBe("no-referrer");
    }
    expect(other!.text()).toContain("Ben Example: an old post");
    expect(other!.text()).toContain("Post unavailable");
    expect(last!.find(".row-title").text()).toBe("Post unavailable");
    expect(last!.text().match(/Post unavailable/g)).toHaveLength(1);
  });
});
