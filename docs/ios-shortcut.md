# Saving links from iPhone (Apple Shortcut)

**The Stash app comes first** ([apps/ios](../apps/ios/README.md)): it signs in with your passkey
(Settings → Account), adds **Stash** to every Share sheet, uploads saves in the background (also
after you go offline), and adds **Save to Stash** to Shortcuts, Spotlight and the Action button.

The Shortcut below is the fallback: no app yet, no passkey, or a device that can't run it. The web
app's **Connect** page → **iPhone / iPad** creates the device, prefills every value and turns to
**Connected ✓** when the first link arrives.

## The two-action Shortcut (no token)

1. In **Shortcuts**, create a shortcut, turn on **Show in Share Sheet** (in **ⓘ**), accept **URLs**
   and **Safari web pages**.
2. **Receive URLs from Share Sheet** (first block).
3. **Open URLs** with `https://<stash>/save?device=<device id>&url=` followed by the **Shortcut
   Input** variable.

Sharing opens `/save` in Safari, which saves with Safari's session and shows **Saved ✓ <title>** with
**Back**; signed out, it goes through the login page and returns. `device` attributes the save to
this iPhone (how Connect sees it arrive).

`url` must be the last parameter: `/save` reads the rest of the address as the link, so a raw
unencoded URL (what Shortcuts inserts) stays whole, `?` and `&` included. A percent-encoded `url`
works too. Optional parameters go before it: `title=<title>`, `device=<id>`.

## Bookmarklet (any browser)

```js
javascript:(()=>{location.href="https://<stash>/save?title="+encodeURIComponent(document.title)+'&url='+encodeURIComponent(location.href)})()
```

## Advanced: save without opening Safari

The guide's **Advanced** disclosure creates a device token. The Shortcut posts to the api directly:

1. **Get URLs from Input**, then **Get Item from List** (First Item).
2. **Text**: `Bearer <token>`.
3. **Get Contents of URL**: `https://<stash>/api/links`, method `POST`, header `Authorization` = the
   **Text** variable, request body `JSON` with a **Text** field `url` = the item from step 1.
4. **Get Dictionary Value** `id` of **Contents of URL**; **If** it has a value, **Show Notification**
   `Saved to Stash`, otherwise show **Contents of URL** (the error).

`POST /api/links` takes `SaveLinkInput` (`packages/contracts/domain/src/link.ts`) and answers `201`
with the link, `401` for a missing or revoked token, `429` when rate limited, `400` for a non-http(s)
URL.

The token is stored in the shortcut in plain text: don't share it, and revoke the device's token in
**Settings → API tokens** if the phone is lost.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `/save` says **Nothing to save** | The Open URLs action must end in `url=` followed by **Shortcut Input** |
| `/save` asks to sign in every time | Safari blocks the cookie (e.g. Private Browsing): sign in in a normal tab |
| **Too many saves** | Wait a minute and share again |
| Advanced: `"_tag": "Unauthorized"` | **Text** must be `Bearer`, one space, the token; create a new token if revoked |
