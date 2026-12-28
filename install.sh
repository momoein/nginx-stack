#!/bin/sh
set -eu

repo_url=${REPO_URL:-https://github.com/momoein/nginx-stack.git}
install_dir=${INSTALL_DIR:-/opt/nginx-stack}
branch=${BRANCH:-master}

error() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

command -v git >/dev/null 2>&1 || error "git is required."
command -v docker >/dev/null 2>&1 || error "Docker Engine is required."
docker compose version >/dev/null 2>&1 || error "Docker Compose v2 is required."

if [ -e "$install_dir" ] && [ ! -d "$install_dir" ]; then
    error "Install path exists but is not a directory: $install_dir"
fi

if [ -d "$install_dir/.git" ]; then
    printf 'Updating %s...\n' "$install_dir"
    git -C "$install_dir" diff --quiet || error "Working tree has local changes: $install_dir"
    git -C "$install_dir" diff --cached --quiet || error "Index has staged changes: $install_dir"
    git -C "$install_dir" fetch --prune origin "$branch"
    git -C "$install_dir" checkout "$branch"
    git -C "$install_dir" pull --ff-only origin "$branch"
elif [ -e "$install_dir" ]; then
    error "Install path is not an nginx-stack checkout: $install_dir"
else
    printf 'Cloning nginx-stack into %s...\n' "$install_dir"
    mkdir -p "$(dirname "$install_dir")"
    git clone --branch "$branch" --single-branch "$repo_url" "$install_dir"
fi

cd "$install_dir"

if [ ! -e .env ]; then
    cp .env.example .env
    printf 'Created %s/.env from .env.example.\n' "$install_dir"
fi

mkdir -p letsencrypt/conf letsencrypt/www letsencrypt/logs static
chmod 700 letsencrypt/conf letsencrypt/logs

docker compose --env-file .env config --quiet
docker compose --env-file .env pull
docker compose --env-file .env up -d
./scripts/reload.sh

printf 'nginx-stack is ready at %s.\n' "$install_dir"
printf 'Edit %s/nginx/conf.d and run %s/scripts/reload.sh after adding a site.\n' \
    "$install_dir" "$install_dir"
