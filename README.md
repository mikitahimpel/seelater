# SeeLater

Links and open tabs from every device in one AI-organized, searchable store, with a Claude MCP
connector. Runs at https://app.seelater.link (api under `/api`, MCP at `/mcp`); only the owner can
sign in. Design: [docs/architecture.md](docs/architecture.md). Deploy: [docs/deploy.md](docs/deploy.md).
```sh
nix develop               # Node, pnpm, XcodeGen, gh, jq; then pnpm install
nix run .#release-ios     # TestFlight build from origin/main (--no-upload: .ipa only)
nix run .#deploy          # stage prod from origin/main (--plan: preview), then a live check
```

Details: [apps/ios](apps/ios/README.md#release), [deploy](docs/deploy.md#deploy).
