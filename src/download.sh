is_gh_url="${is_gh_url:-${GITHUB_MIRROR:-https://github.com}}"
is_gh_api_url="${is_gh_api_url:-${GITHUB_API_MIRROR:-https://api.github.com}}"
# 镜像必须走 https, 否则下载内容可被中间人替换
case $is_gh_url in https://*) ;; *) err "GITHUB_MIRROR 必须以 https:// 开头: $is_gh_url" ;; esac
case $is_gh_api_url in https://*) ;; *) err "GITHUB_API_MIRROR 必须以 https:// 开头: $is_gh_api_url" ;; esac
# 校验下载文件: $1 文件 $2 校验文件地址 $3 校验文件里的文件名 $4 sha256/sha512 $5 可选(校验文件不存在时跳过)
verify_sum() {
    local sumfile=$1.sum expected actual
    if ! _wget -q -t 3 "$2" -O "$sumfile"; then
        [[ $5 ]] && { warn "无校验文件, 跳过校验 (旧版发布包): $2"; return 0; }
        return 1
    fi
    expected=$(awk -v f="$3" '$2 == f {print $1}' "$sumfile")
    [[ $expected ]] || return 1
    actual=$(${4}sum "$1" | awk '{print $1}')
    [[ $actual == "$expected" ]]
}
# 检查 tar 包内容: 拒绝绝对路径、.. 路径、链接和特殊文件, 防止解压写到目录外
tar_check() {
    local list
    list=$(tar -tzf "$1" 2>/dev/null) || return 1
    [[ $list ]] || return 1
    grep -Eq '(^/|(^|/)\.\.(/|$))' <<<"$list" && return 1
    tar -tvzf "$1" 2>/dev/null | grep -qvE '^[d-]' && return 1
    return 0
}
# 先解压到临时目录, 检查通过再移动到位: $1 包 $2 目标目录 $3 strip 层数(可选)
tar_extract() {
    tar_check "$1" || return 1
    local tmp rc
    tmp=$(mktemp -d) || return 1
    tar zxf "$1" ${3:+--strip-components "$3"} -C "$tmp" || { rm -rf "$tmp"; return 1; }
    mkdir -p "$2" && cp -rf "$tmp"/. "$2"/
    rc=$?
    rm -rf "$tmp"
    return $rc
}
get_latest_version() {
    case $1 in
    core)
        name=$is_core_name
        repo=$is_core_repo
        url="${is_gh_api_url}/repos/${is_core_repo}/releases/latest?v=$RANDOM"
        ;;
    sh)
        name="$is_sh_name 脚本"
        repo=$is_sh_repo
        url="${is_gh_api_url}/repos/$is_sh_repo/releases/latest?v=$RANDOM"
        ;;
    caddy)
        name="Caddy"
        repo=$is_caddy_repo
        url="${is_gh_api_url}/repos/$is_caddy_repo/releases/latest?v=$RANDOM"
        ;;
    esac
    [[ $2 ]] && {
        latest_ver=$2
        unset name url repo
        return
    }
    latest_ver=$(_wget -qO- "$url" | grep tag_name | egrep -o 'v([0-9.]+)')
    [[ ! $latest_ver && $repo ]] && {

        latest_ver=$(_wget -qO- "${is_gh_url}/${repo}/releases/latest" | egrep -o 'releases/tag/v[0-9.]+' | head -n1 | egrep -o 'v[0-9.]+')
    }
    [[ ! $latest_ver ]] && {
        err "获取 ${name} 最新版本失败."
    }
    unset name url repo
}
download() {
    get_latest_version "$1" "$2"
    tmpdir=$(mktemp -d) || err "创建临时目录失败."
    case $1 in
    core)
        name=$is_core_name
        tmpfile=$tmpdir/$is_core.tar.gz
        link="${is_gh_url}/${is_core_repo}/releases/download/${latest_ver}/${is_core}-${latest_ver:1}-linux-${is_arch}.tar.gz"
        download_file
        # sing-box 上游不发布校验文件, 只做 tar 内容路径检查
        tar_extract "$tmpfile" "$is_core_dir/bin" 1 || { rm -rf "$tmpdir"; err "解压 ${name} 失败或包内容不安全."; }
        chmod +x "$is_core_bin"
        ;;
    sh)
        name="$is_sh_name 脚本"
        tmpfile=$tmpdir/sh.tar.gz
        link="${is_gh_url}/${is_sh_repo}/releases/download/${latest_ver}/code.tar.gz"
        download_file
        # 新版发布包带 code.tar.gz.sha256; 旧版没有时跳过校验, 不弄坏更新
        verify_sum "$tmpfile" "${link}.sha256" code.tar.gz sha256 optional || { rm -rf "$tmpdir"; err "校验 ${name} 失败."; }
        tar_extract "$tmpfile" "$is_sh_dir" || { rm -rf "$tmpdir"; err "解压 ${name} 失败或包内容不安全."; }
        chmod +x "$is_sh_bin" "${is_sh_bin/$is_sh_name/AiMi}"
        ;;
    caddy)
        name="Caddy"
        tmpfile=$tmpdir/caddy.tar.gz
        link="${is_gh_url}/${is_caddy_repo}/releases/download/${latest_ver}/caddy_${latest_ver:1}_linux_${is_arch}.tar.gz"
        download_file
        # Caddy 上游发布 checksums.txt (sha512)
        verify_sum "$tmpfile" "${is_gh_url}/${is_caddy_repo}/releases/download/${latest_ver}/caddy_${latest_ver:1}_checksums.txt" "caddy_${latest_ver:1}_linux_${is_arch}.tar.gz" sha512 || { rm -rf "$tmpdir"; err "校验 ${name} 失败."; }
        tar_extract "$tmpfile" "$tmpdir" || { rm -rf "$tmpdir"; err "解压 ${name} 失败或包内容不安全."; }
        cp -f "$tmpdir/caddy" "$is_caddy_bin" || { rm -rf "$tmpdir"; err "安装 ${name} 失败：无法复制到 $is_caddy_bin."; }
        chmod +x "$is_caddy_bin" || { rm -rf "$tmpdir"; err "安装 ${name} 失败：无法设置可执行权限."; }
        ;;
    esac
    rm -rf "$tmpdir"
    unset latest_ver
}
download_file() {
    if ! _wget -t 5 -c "$link" -O "$tmpfile"; then
        rm -rf "$tmpdir"
        err "\n下载 ${name} 失败.\n"
    fi
}