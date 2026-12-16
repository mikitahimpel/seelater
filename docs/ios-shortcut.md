# Saving links from iPhone (Apple Shortcut)

The SeeLater app comes first ([apps/ios](../apps/ios/README.md)); this Shortcut is the fallback. The web
app's **Connect** page → **iPhone / iPad** creates the device and prefills every value.

## Two-action Shortcut (no token)

1. In **Shortcuts**, turn on **Show in Share Sheet**, accept **URLs** and **Safari web pages**.
2. **Receive URLs from Share Sheet**, then **Open URLs** with
   `https://<seelater>/save?device=<device id>&url=` followed by **Shortcut Input**.

`/save` saves with Safari's session. `url` must be the last parameter (the rest of the address is the
link); optional `title=`, `device=` go before it.

## Bookmarklet
```js
javascript:(()=>{location.href="https://<seelater>/save?title="+encodeURIComponent(document.title)+'&url='+encodeURIComponent(location.href)})()
```
## Advanced: save without opening Safari

The guide's **Advanced** disclosure creates a device token: **Get URLs from Input**, **Get Item from List** (First Item), **Text** `Bearer <token>`, **Get
Contents of URL** (`https://<seelater>/api/links`, `POST`, header `Authorization` = the Text, JSON body
`url` = the item), **Get Dictionary Value** `id`: if set **Show Notification**, else show the error.

`POST /api/links` takes `SaveLinkInput` (`packages/contracts/domain/src/link.ts`): 201, 401 (missing
or revoked token), 429 (rate limited), 400 (non-http(s) URL). The token sits in the shortcut in plain
text: revoke it in **Settings → API tokens** if the phone is lost.
## Troubleshooting

| Symptom | Fix |
|---|---|
| **Nothing to save** | Open URLs must end in `url=` followed by **Shortcut Input** |
| Asks to sign in every time | Private Browsing blocks the cookie |
| `"_tag": "Unauthorized"` | **Text** is `Bearer`, one space, the token |
