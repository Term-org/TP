TP_PKG_HOMEPAGE=https://github.com/Term-org/TermTui
TP_PKG_DESCRIPTION="Terminal interface tools: tui-choose, tui-input, tui-confirm and tui-files"
TP_PKG_LICENSE="MIT"
TP_PKG_LICENSE_FILES="LICENSE"
TP_PKG_VERSION=0.1.0
TP_PKG_SRCURL="https://github.com/Term-org/TermTui/archive/refs/tags/v${TP_PKG_VERSION}.tar.gz"
TP_PKG_SHA256=

tp_step_configure() {
	command -v cargo > /dev/null 2>&1 || {
		echo "termtui: cargo was not found" >&2
		return 1
	}
}

# Rust links with the compiler of the NDK, which also knows the Android libraries.
tp_step_make() {
	local name="${TP_RUST_TARGET//-/_}"
	local upper="${name^^}"
	export "CARGO_TARGET_${upper}_LINKER=$CC"
	export "CC_${name}=$CC"
	export "AR_${name}=$AR"
	cargo build --release --target "$TP_RUST_TARGET"
}

tp_step_install() {
	local bin
	for bin in tui-choose tui-input tui-confirm tui-files; do
		install -Dm755 "target/$TP_RUST_TARGET/release/$bin" "$TP_STAGE$TP_PREFIX/bin/$bin"
	done
}