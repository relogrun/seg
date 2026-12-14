#!/bin/sh
set -eu

# segd one-line installer & updater (macOS & Linux)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/relogrun/segd/main/install.sh | sh
#   curl -fsSL https://raw.githubusercontent.com/relogrun/segd/main/install.sh | sh -s -- --check
# Optional env vars:
#   SEGD_REPO=relogrun/segd
#   SEGD_VERSION=v0.1.0        (default: latest GitHub release)
#   SEGD_INSTALL_DIR=~/.local/bin
#   SEGD_CHECK=1               (check for updates without installing)
#   SEGD_FORCE=1               (reinstall even if already on target version)

main() {
    REPO="${SEGD_REPO:-relogrun/segd}"
    VERSION="${SEGD_VERSION:-latest}"
    CHECK_ONLY="${SEGD_CHECK:-0}"
    FORCE="${SEGD_FORCE:-0}"

    while [ $# -gt 0 ]; do
        case "$1" in
            --check) CHECK_ONLY=1 ;;
            --force) FORCE=1 ;;
            *)
                echo "segd install: unknown argument '$1'" >&2
                exit 1
                ;;
        esac
        shift
    done
    if [ -n "${SEGD_INSTALL_DIR:-}" ]; then
        INSTALL_DIR="$SEGD_INSTALL_DIR"
    elif [ -n "${HOME:-}" ]; then
        INSTALL_DIR="$HOME/.local/bin"
    else
        echo "segd install: HOME is not set; specify SEGD_INSTALL_DIR" >&2
        exit 1
    fi

    need_cmd() {
        command -v "$1" >/dev/null 2>&1 || {
            echo "segd install: missing required tool '$1'" >&2
            exit 1
        }
    }

    validate_ident() {
        case "$1" in
            ""|*/*|*..*) return 1 ;;
            *[!A-Za-z0-9._-]*) return 1 ;;
            *) return 0 ;;
        esac
    }

    need_cmd curl
    need_cmd tar
    need_cmd uname
    need_cmd mktemp

    REPO_OWNER="${REPO%%/*}"
    REPO_NAME="${REPO#*/}"
    if [ "$REPO_OWNER/$REPO_NAME" != "$REPO" ] || ! validate_ident "$REPO_OWNER" || ! validate_ident "$REPO_NAME"; then
        echo "segd install: invalid SEGD_REPO '$REPO' (expected owner/repo)" >&2
        exit 1
    fi

    OS="$(uname -s)"
    ARCH="$(uname -m)"

    case "$OS" in
        Darwin)
            if [ "$ARCH" = "x86_64" ] && [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = "1" ]; then
                ARCH="arm64"
            fi
            case "$ARCH" in
                arm64|aarch64) TARGET="aarch64-apple-darwin" ;;
                x86_64)        TARGET="x86_64-apple-darwin" ;;
                *) echo "segd install: unsupported macOS arch '$ARCH'" >&2; exit 1 ;;
            esac
            ;;
        Linux)
            case "$ARCH" in
                x86_64|amd64)  TARGET="x86_64-unknown-linux-musl" ;;
                aarch64|arm64) TARGET="aarch64-unknown-linux-musl" ;;
                *) echo "segd install: unsupported Linux arch '$ARCH'" >&2; exit 1 ;;
            esac
            ;;
        *)
            echo "segd install: unsupported OS '$OS' (use install.ps1 on Windows)" >&2
            exit 1
            ;;
    esac

    if [ "$VERSION" = "latest" ]; then
        LATEST_URL="$(curl --proto '=https' --tlsv1.2 -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest" || true)"
        LATEST_URL="${LATEST_URL%%\?*}"
        LATEST_URL="${LATEST_URL%/}"
        case "$LATEST_URL" in
            */releases/tag/*) VERSION="${LATEST_URL##*/releases/tag/}" ;;
            *) VERSION="" ;;
        esac
        if [ -z "$VERSION" ] || [ "$VERSION" = "latest" ]; then
            echo "segd install: could not resolve latest release tag for $REPO (set SEGD_VERSION=v0.1.0)" >&2
            exit 1
        fi
    fi

    if ! validate_ident "$VERSION"; then
        echo "segd install: invalid SEGD_VERSION '$VERSION'" >&2
        exit 1
    fi

    EXISTING_BIN=""
    if [ -x "$INSTALL_DIR/segd" ]; then
        EXISTING_BIN="$INSTALL_DIR/segd"
    elif [ "$CHECK_ONLY" = "1" ] && command -v segd >/dev/null 2>&1; then
        EXISTING_BIN="$(command -v segd)"
    fi

    INSTALLED_VER=""
    if [ -n "$EXISTING_BIN" ]; then
        RAW_VER="$("$EXISTING_BIN" --version 2>/dev/null | { read -r _name ver _rest; printf '%s' "${ver:-}"; } || true)"
        if [ -n "$RAW_VER" ]; then
            case "$RAW_VER" in
                v*) INSTALLED_VER="$RAW_VER" ;;
                *)  INSTALLED_VER="v$RAW_VER" ;;
            esac
        fi
    fi

    if [ "$CHECK_ONLY" = "1" ]; then
        if [ -z "$INSTALLED_VER" ]; then
            echo "segd is not installed (latest: $VERSION)"
        elif [ "$INSTALLED_VER" = "$VERSION" ]; then
            echo "segd $VERSION is up to date ($EXISTING_BIN)"
        else
            echo "Update available: $INSTALLED_VER -> $VERSION ($EXISTING_BIN)"
        fi
        exit 0
    fi

    if [ "$FORCE" != "1" ] && [ -x "$INSTALL_DIR/segd" ] && [ "$INSTALLED_VER" = "$VERSION" ]; then
        echo "segd $VERSION is already up to date ($INSTALL_DIR/segd)"
        exit 0
    fi

    ARCHIVE="segd-${VERSION}-${TARGET}.tar.gz"
    BASE_URL="https://github.com/$REPO/releases/download/$VERSION"

    TMP_DIR="$(mktemp -d)"
    STAGE_BIN=""
    cleanup() {
        [ -n "${STAGE_BIN:-}" ] && rm -f "$STAGE_BIN"
        [ -n "${TMP_DIR:-}" ] && rm -rf "$TMP_DIR"
    }
    trap cleanup EXIT
    trap 'cleanup; exit 130' INT
    trap 'cleanup; exit 143' TERM
    trap 'cleanup; exit 129' HUP

    if [ -n "$INSTALLED_VER" ] && [ "$INSTALLED_VER" != "$VERSION" ]; then
        echo "Upgrading segd ${INSTALLED_VER} -> ${VERSION} (${TARGET})..."
    else
        echo "Downloading segd ${VERSION} (${TARGET})..."
    fi
    curl --proto '=https' --tlsv1.2 -fsSL "$BASE_URL/$ARCHIVE" -o "$TMP_DIR/$ARCHIVE"
    curl --proto '=https' --tlsv1.2 -fsSL "$BASE_URL/SHA256SUMS" -o "$TMP_DIR/SHA256SUMS"

    EXPECTED=""
    while IFS=' 	' read -r sum fname _rest || [ -n "${sum:-}" ]; do
        fname="$(printf '%s' "${fname:-}" | tr -d '\r')"
        fname="${fname#\*}"
        if [ "$fname" = "$ARCHIVE" ]; then
            EXPECTED="$sum"
            break
        fi
    done < "$TMP_DIR/SHA256SUMS"

    if [ -z "$EXPECTED" ]; then
        echo "segd install: '$ARCHIVE' not found in SHA256SUMS" >&2
        exit 1
    fi

    if command -v sha256sum >/dev/null 2>&1; then
        ACTUAL="$(sha256sum "$TMP_DIR/$ARCHIVE" | { read -r s _rest; printf '%s' "$s"; })"
    elif command -v shasum >/dev/null 2>&1; then
        ACTUAL="$(shasum -a 256 "$TMP_DIR/$ARCHIVE" | { read -r s _rest; printf '%s' "$s"; })"
    elif command -v openssl >/dev/null 2>&1; then
        ACTUAL="$(openssl dgst -sha256 < "$TMP_DIR/$ARCHIVE")"
        ACTUAL="${ACTUAL##* }"
    else
        echo "segd install: missing sha256sum, shasum, or openssl to verify SHA256SUMS" >&2
        exit 1
    fi

    EXPECTED_LC="$(printf '%s' "$EXPECTED" | tr 'A-F' 'a-f')"
    ACTUAL_LC="$(printf '%s' "$ACTUAL" | tr 'A-F' 'a-f')"
    case "$EXPECTED_LC" in
        *[!0-9a-f]*)
            echo "segd install: invalid checksum format in SHA256SUMS" >&2
            exit 1
            ;;
    esac
    if [ "${#EXPECTED_LC}" -ne 64 ] || [ "$ACTUAL_LC" != "$EXPECTED_LC" ]; then
        echo "segd install: checksum mismatch for $ARCHIVE!" >&2
        echo "  expected: $EXPECTED_LC" >&2
        echo "  actual:   $ACTUAL_LC" >&2
        exit 1
    fi

    mkdir -p "$TMP_DIR/extract"
    tar -xzf "$TMP_DIR/$ARCHIVE" -C "$TMP_DIR/extract"
    if [ ! -f "$TMP_DIR/extract/segd" ] || [ -L "$TMP_DIR/extract/segd" ]; then
        echo "segd install: archive did not contain regular file 'segd'" >&2
        exit 1
    fi

    mkdir -p "$INSTALL_DIR"
    STAGE_BIN="$(mktemp "$INSTALL_DIR/.segd.tmp.XXXXXX")"
    cp "$TMP_DIR/extract/segd" "$STAGE_BIN"
    chmod 0755 "$STAGE_BIN"

    if [ "$OS" = "Darwin" ] && command -v xattr >/dev/null 2>&1; then
        xattr -d com.apple.quarantine "$STAGE_BIN" 2>/dev/null || true
    fi

    mv -f "$STAGE_BIN" "$INSTALL_DIR/segd"
    STAGE_BIN=""

    echo "Installed segd to $INSTALL_DIR/segd"
    "$INSTALL_DIR/segd" --version || true

    case ":${PATH:-}:" in
        *":$INSTALL_DIR:"*) ;;
        *)
            echo ""
            echo "Add $INSTALL_DIR to your PATH, e.g.:"
            echo "  export PATH=\"$INSTALL_DIR:\$PATH\""
            ;;
    esac
}

main "$@"
