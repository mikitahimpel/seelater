# shellcheck shell=bash
# `nix run .#deploy -- [--plan] [<git ref>]`: deploys stage `prod` (the api, MCP, web app and
# landing page in alchemy.run.ts) from a commit, default `origin/main`, then checks the live site.
# `--plan` stops after Alchemy's plan, changing nothing. See docs/deploy.md, "Deploy".

usage="usage: nix run .#deploy -- [--plan] [<git ref>]"
plan_only=0
ref="origin/main"
for argument in "$@"; do
  case "$argument" in
    --plan) plan_only=1 ;;
    -h | --help)
      echo "$usage"
      exit 0
      ;;
    -*) die "unknown option: $argument ($usage)" ;;
    *) ref="$argument" ;;
  esac
done

find_repo_root
load_secrets "stash deploy" "$@"
require_env CLOUDFLARE_API_TOKEN CLOUDFLARE_ACCOUNT_ID ANTHROPIC_API_KEY

say "Commit"
sha="$(resolve_commit "$ref")"
require_green_ci "$sha"
echo "$sha, CI green"

say "Checkout"
make_checkout "$sha"
cd "$release_checkout"
pnpm install --frozen-lockfile

say "Plan"
pnpm exec alchemy plan --stage prod
if [[ "$plan_only" == "1" ]]; then
  exit 0
fi

say "Deploy $sha"
pnpm exec alchemy deploy --stage prod --yes

say "Check the live site"
web_domain="$(alchemy_value PROD_DOMAIN)"
landing_domain="$(alchemy_value LANDING_DOMAIN)"
STASH_WEB_URL="https://$web_domain" \
  STASH_MCP_URL="https://$web_domain/mcp" \
  STASH_D1_DATABASE="$(alchemy_value Database)" \
  pnpm --filter @stash/web check:live
landing_status="$(curl -s -o /dev/null -w '%{http_code}' "https://$landing_domain/")"
if [[ "$landing_status" != "200" ]]; then
  die "https://$landing_domain/ answered $landing_status"
fi
echo "https://$landing_domain/ answered 200"

say "Done"
echo "Deployed $sha to https://$web_domain and https://$landing_domain"
