# stash

Links and open tabs from every device in one AI-organized, searchable stash, with a Claude MCP connector.

Runs at **https://app.seelater.link**: web app, api under `/api`, MCP server at
`https://app.seelater.link/mcp` (add it to Claude as a custom connector). The former address
`stash.mikitahimpel.com` redirects there. Only the owner can sign in.

Design: [docs/architecture.md](docs/architecture.md). Your own deploy: [docs/deploy.md](docs/deploy.md).

## Develop and release

Everything is defined in [`flake.nix`](flake.nix). On a Mac with Nix, the Xcode the flake names, and
a `.env` copied from [`.env.example`](.env.example) (Proton Pass references only):

```sh
nix develop               # Node, pnpm, XcodeGen, gh, jq; then pnpm install
nix run .#release-ios     # TestFlight build of the iPhone app from origin/main
nix run .#deploy          # stage prod on Cloudflare from origin/main, then a live-site check
```

Both build a clean checkout of a commit whose CI passed. `nix run .#deploy -- --plan` only
previews; `nix run .#release-ios -- --no-upload` stops at a signed .ipa. See
[apps/ios/README.md](apps/ios/README.md#release) and [docs/deploy.md](docs/deploy.md#deploy).
