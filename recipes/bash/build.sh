PKG_CODE="SSTbash"
VERSION="5.3"
URL="https://ftpmirror.gnu.org/gnu/bash/bash-5.3.tar.gz"
SHA256="0d5cd86965f869a26cf64f4b71be7b96f90a3ba8b3d74e27e8e9d9d5550f31ba"

build_bash() {
    banner "Building: bash ${VERSION}"
    ensure_deps bash || return 1
    local dest="${STAGING}/bash"
    rm -rf "$dest" "${WORK}/bash-${VERSION}"

    download "${URL}" "${SOURCES}/bash-${VERSION}.tar.gz"
    verify_sha256 "${SOURCES}/bash-${VERSION}.tar.gz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/bash-${VERSION}.tar.gz"

    # bash cross-compilation: manual instead of std_cross_build because
    # man2html (a support tool) fails to link during cross-compile;
    # we use make -k to continue past it.  Every target-fact cache
    # entry (including bash_cv_* and gt_cv_*) lives in
    # cross-build-userland/sst-config.cache and is exported as env
    # by source_sst_cache below — autoconf honours env before its own
    # --cache-file, so no per-package config.cache is needed.
    local builddir="${WORK}/bash-build"
    rm -rf "$builddir"
    mkdir -p "$builddir"
    cd "$builddir"

    source_sst_cache
    # The target links libsolcompat, which supplies getrandom.
    local -x ac_cv_func_getrandom=yes

    log "  Configuring bash..."
    "${WORK}/bash-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --with-sysroot="${SYSROOT}" \
        --with-installed-readline="${SYSROOT}${PREFIX}" \
        --with-curses \
        --disable-nls \
        --without-bash-malloc \
        CC="${CC}" \
        CXX="${CXX}" \
        AR="${AR}" \
        AS="${AS}" \
        LD="${LD}" \
        RANLIB="${RANLIB}" \
        STRIP="${STRIP}" \
        NM="${NM}" \
        CPPFLAGS="${COMMON_CPPFLAGS}" \
        CFLAGS="${COMMON_CFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LIBS="${COMMON_LIBS} -lncursesw" \
        > "${LOGS}/bash-configure.log" 2>&1 \
    || { log "  Configure FAILED. Last 50 lines:"; tail -50 "${LOGS}/bash-configure.log"; return 1; }

    log "  Building bash (make -k to continue past man2html)..."
    make -k -j"${NPROC}" > "${LOGS}/bash-make.log" 2>&1 || true

    # Verify the bash binary was actually built
    if [ ! -f "$builddir/bash" ]; then
        log "  BUILD FAILED: bash binary not produced. Last 30 lines:"
        tail -30 "${LOGS}/bash-make.log"
        return 1
    fi
    log "  bash binary built successfully"

    log "  Installing bash to staging..."
    make -k install DESTDIR="${dest}" > "${LOGS}/bash-install.log" 2>&1 || true

    # Ensure the bash binary is installed (make install may fail on man2html)
    if [ -f "$builddir/bash" ]; then
        mkdir -p "${dest}${PREFIX}/bin"
        cp "$builddir/bash" "${dest}${PREFIX}/bin/bash"
        ${STRIP} "${dest}${PREFIX}/bin/bash" 2>/dev/null || true
        # Create sh symlink
        ln -sf bash "${dest}${PREFIX}/bin/sh"
    fi

    # `make -k install` skips the man2html-driven doc install when the
    # cross-compile fails to produce a runnable man2html. Stage the .1
    # source files directly so the man traits token is satisfied and
    # users get usable man pages on the target.
    local bash_doc_dir="${WORK}/bash-${VERSION}/doc"
    if [ -d "${bash_doc_dir}" ]; then
        mkdir -p "${dest}${PREFIX}/share/man/man1"
        for man_page in "${bash_doc_dir}"/*.1; do
            [ -f "${man_page}" ] && cp "${man_page}" "${dest}${PREFIX}/share/man/man1/"
        done
    fi

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/bash"
}
