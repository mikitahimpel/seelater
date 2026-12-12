# stash

Collect links and open tabs from every device into one AI-organized, searchable stash — with a Claude MCP connector.

It runs at **https://app.seelater.link**: the web app, the api under `/api`, and the MCP server at `https://app.seelater.link/mcp` (add that URL to Claude as a custom connector). The former address `stash.mikitahimpel.com` redirects there. Only the owner can sign in.

See [docs/architecture.md](docs/architecture.md) for the design and [docs/deploy.md](docs/deploy.md) for deploying your own.

## Develop and release

Everything is defined in the repo ([`flake.nix`](flake.nix)). On a Mac with Nix, the Xcode version
the flake names, and a `.env` copied from [`.env.example`](.env.example) (Proton Pass references
only):

```sh
nix develop               # the tools: Node, pnpm, XcodeGen, gh, jq; then pnpm install
nix run .#release-ios     # a TestFlight build of the iPhone app from origin/main
nix run .#deploy          # stage prod on Cloudflare from origin/main, then a check of the live site
```

Both release commands build a clean checkout of a commit whose CI passed, never the working copy.
`nix run .#deploy -- --plan` only previews; `nix run .#release-ios -- --no-upload` stops at a
signed .ipa. See [apps/ios/README.md](apps/ios/README.md#release) and
[docs/deploy.md](docs/deploy.md#deploy).

