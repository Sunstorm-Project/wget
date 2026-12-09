PKG_CODE="SSTwget"
VERSION="1.25.0"
URL="https://ftpmirror.gnu.org/gnu/wget/wget-1.25.0.tar.gz"
SHA256="766e48423e79359ea31e41db9e5c289675947a7fcf2efdcedb726ac9d0da3784"

build_wget() {
    banner "Building: wget ${VERSION}"
    local dest="${STAGING}/wget"
    rm -rf "$dest" "${WORK}/wget-${VERSION}"

    download "${URL}" "${SOURCES}/wget-${VERSION}.tar.gz"
    verify_sha256 "${SOURCES}/wget-${VERSION}.tar.gz" "${SHA256}"
    cd "$WORK" && tar xf "${SOURCES}/wget-${VERSION}.tar.gz"

    # gnulib's posix_spawn_file_actions_addchdir module (pulled in via
    # spawn-pipe) sets REPLACE_POSIX_SPAWN=1 when the Android-only
    # posix_spawn_file_actions_{add,addf}chdir_np aliases are missing.
    # That triggers a typedef rename of posix_spawn_file_actions_t to
    # rpl_posix_spawn_file_actions_t, which then conflicts with the
    # standardized declaration libsolcompat puts in <spawn.h>.  Pretend
    # the _np variants exist (they don't) so REPLACE_POSIX_SPAWN stays
    # 0, and rewrite gnulib's _np call site to the standardized name
    # libsolcompat actually exports.  Solaris cross-guess for
    # posix_spawnp_secure_exec is "no", which is the other path that
    # would force REPLACE_POSIX_SPAWN=1; preset that too.
    sed -i 's/posix_spawn_file_actions_addchdir_np /posix_spawn_file_actions_addchdir /g' \
        "${WORK}/wget-${VERSION}/lib/spawn_faction_addchdir.c"

    # Custom build — wget's configure (like sudo) runs the basic CC test
    # with LIBS, and -lsolcompat -lnsl -lsocket break the minimal conftest
    # link.  Pass LIBS="" to configure, supply the real libraries at make time.
    local build_dir="${WORK}/wget-build"
    rm -rf "${build_dir}"
    mkdir -p "${build_dir}"
    cd "${build_dir}"

    # Load shared SST cross-compile cache — provides gl_cv_*, ac_cv_*,
    # and getaddrinfo probes so wget's gnulib-derived configure doesn't
    # retest Solaris 7 facts already captured in sst-config.cache.
    source_sst_cache

    # Per the patch above, claim the Android _np aliases exist so
    # gnulib does not flip REPLACE_POSIX_SPAWN.  Also short-circuit the
    # secure-exec / spawn-works probes (cross-compile guesses for
    # solaris* default to "no" on the secure-exec path).
    export ac_cv_func_posix_spawn_file_actions_addchdir_np=yes
    export gl_cv_onwards_func_posix_spawn_file_actions_addchdir_np=yes
    export gl_cv_func_posix_spawn_works=yes
    export gl_cv_func_posix_spawn_secure_exec=yes
    export gl_cv_func_posix_spawnp_secure_exec=yes

    log "  Configuring wget..."
    "${WORK}/wget-${VERSION}/configure" \
        --host="${TARGET}" \
        --build="${BUILD}" \
        --prefix="${PREFIX}" \
        --with-sysroot="${SYSROOT}" \
        --with-ssl=openssl \
        --with-openssl="${SYSROOT}${PREFIX}" \
        --without-metalink \
        --disable-nls \
        --disable-ipv6 \
        CC="${CC}" \
        CXX="${CXX}" \
        AR="${AR}" \
        AS="${AS}" \
        LD="${LD}" \
        RANLIB="${RANLIB}" \
        STRIP="${STRIP}" \
        NM="${NM}" \
        OPENSSL_CFLAGS="-I${SYSROOT}${PREFIX}/include" \
        OPENSSL_LIBS="-lssl -lcrypto" \
        CPPFLAGS="${COMMON_CPPFLAGS}" \
        CFLAGS="${COMMON_CFLAGS}" \
        CXXFLAGS="${COMMON_CFLAGS}" \
        LDFLAGS="${COMMON_LDFLAGS}" \
        LIBS="" \
        > "${LOGS}/wget-configure.log" 2>&1 \
    || {
        log "  Configure FAILED. Last 50 lines:"
        tail -50 "${LOGS}/wget-configure.log"
        return 1
    }

    log "  Building wget..."
    logged_make "${LOGS}/wget-make.log" -j"${NPROC}" \
        LIBS="${COMMON_LIBS} -lssl -lcrypto -lz -lpcre2-8"

    log "  Installing wget to staging..."
    logged_make "${LOGS}/wget-install.log" install DESTDIR="${dest}"

    pkg_staging "${PKG_CODE}" "${VERSION}" "${dest}" "${PACKAGES_DIR}/wget"
}
