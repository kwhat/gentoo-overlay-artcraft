# Copyright 1999-2026 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

# @ECLASS: artcraft-cargo.eclass
# @MAINTAINER:
# Alex Barker <alex@1stleg.com>
# @SUPPORTED_EAPIS: 8
# @BLURB: Unpack pinned Cargo Git dependencies for offline ArtCraft builds

case ${EAPI} in
	8) ;;
	*) die "${ECLASS}: unsupported EAPI ${EAPI}" ;;
esac

PYTHON_COMPAT=( python3_{11..14} )
inherit cargo python-any-r1

BDEPEND="${PYTHON_DEPS}"

artcraft-cargo_pkg_setup() {
	rust_pkg_setup
	python-any-r1_pkg_setup
}

artcraft-cargo_src_prepare() {
	default

	# Cargo's Git patches are keyed by URL, so use paths to keep dependencies
	# from distinct revisions of the same Git repository independent.
	"${EPYTHON}" - "${WORKDIR}" <<'PY' || die "failed to prepare offline Cargo dependencies"
import collections
import json
import pathlib
import re
import sys
import tomllib
import urllib.parse

workdir = pathlib.Path(sys.argv[1])
lock = tomllib.loads(pathlib.Path("Cargo.lock").read_text())
packages = lock["package"] + lock.get("patch", {}).get("unused", [])
git_packages = [p for p in packages if p.get("source", "").startswith("git+")]
versions = collections.Counter((p["name"], p["version"]) for p in git_packages)
archives = {}
paths = {}
manifests = set(pathlib.Path.cwd().rglob("Cargo.toml"))

for package in git_packages:
    source = urllib.parse.urlsplit(package["source"].removeprefix("git+"))
    url = f"{source.scheme}://{source.netloc}{source.path.removesuffix('.git')}"
    repo = url.rsplit("/", 1)[1]
    revision = urllib.parse.parse_qs(source.query)["rev"][0]
    commit = source.fragment
    root = workdir / f"{repo}-{commit}"
    if root not in archives:
        archives[root] = collections.defaultdict(list)
        for manifest in root.rglob("Cargo.toml"):
            data = tomllib.loads(manifest.read_text())
            if name := data.get("package", {}).get("name"):
                archives[root][name].append(manifest)
        workspace = root / "Cargo.toml"
        if workspace.is_file():
            manifests.add(workspace)

    name, version = package["name"], package["version"]
    candidates = archives[root][name]
    if len(candidates) != 1:
        raise ValueError(f"expected one manifest for {name} in {root}, found {candidates}")
    manifest = candidates[0]
    manifests.add(manifest)
    paths[url, revision, name] = manifest.parent

    # Cargo.lock has no source identifier for path crates. Distinguish
    # duplicate versions with SemVer build metadata, which requirements ignore.
    if versions[name, version] > 1:
        text = manifest.read_text()
        suffix = f".git.{commit}" if "+" in version else f"+git.{commit}"
        version_line = f'version = "{version}{suffix}"'
        start, header, package_text = text.partition("[package]\n")
        section, next_header, rest = package_text.partition("\n[")
        section, count = re.subn(r"^version(?:\.workspace)?\s*=.*$", version_line, section, flags=re.M)
        if count != 1:
            raise ValueError(f"could not set the package version in {manifest}")
        manifest.write_text(start + header + section + next_header + rest)

dependency = re.compile(r"^([\w-]+)\s*=\s*(\{.*\})", re.M)
git_field = re.compile(r'\bgit\s*=\s*"[^"]+"')
revision_field = re.compile(r'\brev\s*=\s*"[^"]+"\s*,\s*|,\s*\brev\s*=\s*"[^"]+"')

for manifest in sorted(manifests):
    text = manifest.read_text()

    def replace_git(match):
        key, table = match.groups()
        if not git_field.search(table):
            return match[0]
        spec = tomllib.loads(f"value = {table}")["value"]
        url = spec["git"].removesuffix(".git")
        path = paths.get((url, spec.get("rev"), spec.get("package", key)))
        if path is None:
            # A manifest can also declare dependencies outside the app's lockfile.
            return match[0]
        table = revision_field.sub("", table)
        table = git_field.sub(lambda _: f"path = {json.dumps(str(path))}", table)
        return f"{key} = {table}"

    updated = dependency.sub(replace_git, text)
    if updated != text:
        manifest.write_text(updated)
PY
}

artcraft-cargo_src_configure() {
	# Refresh Git-to-path lockfile entries from the local sources.
	cargo_src_configure --offline -p "${PN}" -p "${PN}-cli"
}

EXPORT_FUNCTIONS pkg_setup src_prepare src_configure
