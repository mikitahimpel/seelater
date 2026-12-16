# shellcheck shell=bash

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
load_secrets "seelater deploy" "$@"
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
SEELATER_WEB_URL="https://$web_domain" \
  SEELATER_MCP_URL="https://$web_domain/mcp" \
  SEELATER_D1_DATABASE="$(alchemy_value Database)" \
  pnpm --filter @seelater/web check:live
landing_status="$(curl -s -o /dev/null -w '%{http_code}' "https://$landing_domain/")"
if [[ "$landing_status" != "200" ]]; then
  die "https://$landing_domain/ answered $landing_status"
fi
echo "https://$landing_domain/ answered 200"

say "Done"
echo "Deployed $sha to https://$web_domain and https://$landing_domain"
