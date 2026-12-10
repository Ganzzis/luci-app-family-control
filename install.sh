#!/bin/sh
# Family Control installer for OpenWrt 25.12 with APK.
set -eu
export LC_ALL=C
umask 077
app=luci-app-family-control
lang=luci-i18n-family-control-ru
base=https://github.com/Ganzzis/luci-app-family-control/releases
state=/etc/family-control-installer
config=/etc/config/family_control
embedded_release_key=
operation=${1:-install}
[ "$#" -eq 0 ] || shift
version=
key="$state/release.pub"
russian=0
case "${LANG:-}" in ru*) russian=1 ;; esac

say() { if [ "$russian" = 1 ]; then printf '%s\n' "$2"; else printf '%s\n' "$1"; fi; }
die() { say "$1" "$2" >&2; exit 1; }
usage() {
	say 'Family Control: install|update|uninstall|status|rollback|help [--version X.Y.Z-rN] [--key FILE] [--lang en|ru]' \
		'Family Control: install|update|uninstall|status|rollback|help [--version X.Y.Z-rN] [--key ФАЙЛ] [--lang en|ru]'
}
while [ "$#" -gt 0 ]; do
	[ "$#" -ge 2 ] || { usage >&2; exit 2; }
	case "$1" in
		--version) version=$2 ;;
		--key) key=$2 ;;
		--lang) case "$2" in en) russian=0 ;; ru) russian=1 ;; *) exit 2 ;; esac ;;
		*) usage >&2; exit 2 ;;
	esac
	shift 2
done
case "$operation" in help) usage; exit 0 ;; install|update|uninstall|status|rollback) ;; *) usage >&2; exit 2 ;; esac
valid_version() { printf '%s\n' "$1" | grep -Eq '^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}-r[0-9]{1,4}$' && [ "${#1}" -le 20 ] && [ "$(printf '%s' "$1" | wc -l)" -eq 0 ]; }
if [ -n "$version" ]; then
	valid_version "$version" || die 'Invalid package version.' 'Недопустимая версия пакета.'
	case "$operation" in install|update) ;; *) usage >&2; exit 2 ;; esac
fi
[ "$(id -u)" -eq 0 ] || die 'Run as root.' 'Запустите от root.'
[ -r /etc/openwrt_release ] && command -v apk >/dev/null ||
	die 'This build requires OpenWrt with APK. OPKG is unsupported.' 'Требуется OpenWrt с APK. OPKG пока не поддерживается.'
# Read only literal values, without executing distribution metadata.
release_value() { sed -n "s/^$1='\([^']*\)'$/\1/p" /etc/openwrt_release; }
release=$(release_value DISTRIB_RELEASE)
target=$(release_value DISTRIB_TARGET)
arch=$(apk --print-arch)
model=$(cat /tmp/sysinfo/model 2>/dev/null || printf unknown)
installed_version() {
	apk list --installed "$1" 2>/dev/null |
		sed -n "s/^$1-\([0-9][0-9.]*-r[0-9][0-9]*\) .*/\1/p"
}
current_version() { installed_version "$app"; }

current=$(current_version)
if [ -z "$current" ] && apk info -e "$app" >/dev/null 2>&1; then
	die 'Unknown installed version.' 'Неизвестная установленная версия.'
fi
say "Family Control | $model | OpenWrt $release | $target | $arch" "Family Control | $model | OpenWrt $release | $target | $arch"
say "Installed: ${current:-none}" "Установленная версия: ${current:-нет}"
[ "$operation" != status ] || exit 0
case "$release" in 25.12.[0-9]*) ;; *) die 'Unsupported OpenWrt. Expected 25.12.x.' 'Неподдерживаемая OpenWrt. Требуется 25.12.x.' ;; esac
printf '%s\n' "$release" | grep -Eq '^25\.12\.[0-9]+$' ||
	die 'Use a stable OpenWrt 25.12 build.' 'Требуется стабильная OpenWrt 25.12.'

mkdir -p "$state"
# mkdir works even on firmware with no flock applet. An abrupt power cut leaves
# a lock for the administrator to inspect alongside the persistent backup.
mkdir "$state/lock" 2>/dev/null ||
	die 'Another installer is active or a prior run was interrupted. Inspect the installer lock.' 'Установщик занят или был прерван. Проверьте его блокировку.'
temp=
trap '[ -z "$temp" ] || rm -rf "$temp"; rmdir "$state/lock"' EXIT
trap 'exit 1' HUP INT TERM
[ -z "$current" ] || valid_version "$current" || die 'Unknown installed version.' 'Неизвестная установленная версия.'
repo='--repositories-file=/dev/null'
apklocal() { apk --interactive=no --network=no --cache=no "$repo" "$@"; }

# A removal simulation can include automatic orphan removal. Preserve each
# non-app package exactly at its current version before removing the app.
remove() {
	for package in "$app" "$lang"; do
		if apk info -e "$package" >/dev/null 2>&1; then set -- "$@" "$package"; fi
	done
	[ "$#" -gt 0 ] || return 0
	apklocal del --simulate "$@" > "$state/removal-plan" || return 1
	awk -v app="$app" -v lang="$lang" '
		/ Purging | Removing / && $3 != app && $3 != lang {
			if ($3 !~ /^[A-Za-z0-9_][A-Za-z0-9_.+-]*$/ || $4 !~ /^\([A-Za-z0-9_.+~-]+\)$/) exit 1
			version=$4; gsub(/[()]/, "", version); print $3 "=" version
		}' "$state/removal-plan" > "$state/retain" || return 1
	while IFS= read -r constraint; do
		apklocal add "$constraint" || return 1
	done < "$state/retain"
	apklocal del --simulate "$@" > "$state/removal-plan" || return 1
	awk -v app="$app" -v lang="$lang" '
		/^\([0-9]+\/[0-9]+\)/ && (($2 != "Purging" && $2 != "Removing") || ($3 != app && $3 != lang)) { exit 1 }
		' "$state/removal-plan" || return 1
	apklocal del "$@"
}
backup_config() {
	if [ -f "$config" ]; then
		cp -p "$config" "$state/config-backup.new"
		mv "$state/config-backup.new" "$state/config-backup"
	else
		rm -f "$state/config-backup"
	fi
}
restore_config() {
	if [ -f "$state/config-backup" ]; then
		cp -p "$state/config-backup" "$config.installer-new" && mv "$config.installer-new" "$config"
	fi
}
if [ "$operation" = uninstall ]; then
	backup_config
	trap '' HUP INT TERM
	remove || die 'Removal failed. See the saved configuration and APK plan.' 'Ошибка удаления. Проверьте резервную копию и план APK.'
	say 'Family Control removed.' 'Family Control удалён.'
	exit 0
fi
[ "$operation" != update ] || [ -n "$current" ] ||
	die 'Install Family Control first.' 'Сначала установите Family Control.'
[ "$operation" != rollback ] || [ -n "$current" ] ||
	die 'No installed version to roll back.' 'Нет установленной версии для отката.'

for tool in wget usign sha256sum df; do
	command -v "$tool" >/dev/null || die "Required tool missing: $tool." "Не найдена утилита: $tool."
done
temp=$(mktemp -d /tmp/family-control-install.XXXXXX)
if [ -s "$key" ]; then
	cp "$key" "$temp/release.pub"
elif [ "$key" = "$state/release.pub" ] && [ -n "$embedded_release_key" ]; then
	printf '%s\n' 'untrusted comment: Family Control release key' "$embedded_release_key" > "$temp/release.pub"
else
	die 'Provide the independently trusted release public key with --key.' 'Укажите доверенный публичный ключ релиза через --key.'
fi
space() {
	available=$(df -kP "$1" | awk 'END {print $4}')
	case "$available" in ''|*[!0-9]*) return 1 ;; esac
	[ "$available" -ge "$2" ]
}
overlay=/overlay
[ -d "$overlay" ] || overlay=/
space /tmp 2048 && space "$overlay" 4096 ||
	die 'Not enough space in /tmp or overlay.' 'Недостаточно места в /tmp или overlay.'

fetch() ( ulimit -f 8192; wget -q -T 40 -O "$2" "$1" )
validate() {
	dir=$1
	usign -V -p "$temp/release.pub" -m "$dir/family-control.manifest" -x "$dir/family-control.manifest.sig" >/dev/null ||
		return 1
	version_signed=$(sed -n 's/^version=//p' "$dir/family-control.manifest")
	valid_version "$version_signed" || return 1
	awk -v version="$version_signed" -v target="$target" -v arch="$arch" -v app="$app" -v lang="$lang" '
		NR==1 {if ($0 != "family-control-apk-v1") exit 1}
		NR==2 {if ($0 != "version=" version) exit 1}
		NR==3 {if ($0 != "openwrt=25.12") exit 1}
		NR==4 {if ($0 != "target=" target) exit 1}
		NR==5 {if ($0 != "arch=" arch) exit 1}
		NR==6 || NR==7 {
			name=(NR==6 ? app : lang) "-" version ".apk"
			if (length($1)!=64 || $1 !~ /^[0-9a-f]+$/ || NF!=2 || $2!=name) exit 1
			print $1 "  " name
		}
		END {if (NR!=7) exit 1}
	' "$dir/family-control.manifest" > "$dir/SHA256SUMS"
}
packages() {
	dir=$1
	release_url=$2
	stem=$3
	mkdir -p "$dir"
	fetch "$release_url/$stem.manifest" "$dir/family-control.manifest" &&
	fetch "$release_url/$stem.manifest.sig" "$dir/family-control.manifest.sig" &&
	validate "$dir" || return 1
	# Only authenticated data determine which two (fixed-name) files are fetched.
	for package in "$app" "$lang"; do
		name="$package-$version_signed.apk"
		fetch "$release_url/$name" "$dir/$name" || return 1
	done
	(cd "$dir" && sha256sum -c SHA256SUMS)
}
restore_packages() {
	dir=$1
	validate "$dir" && (cd "$dir" && sha256sum -c SHA256SUMS) || return 1
	apklocal add --allow-untrusted "$dir/$app-$version_signed.apk" "$dir/$lang-$version_signed.apk"
}

if [ "$operation" = rollback ]; then
	[ -r "$state/previous" ] && read -r previous < "$state/previous" && valid_version "$previous" ||
		die 'No authenticated previous packages are saved.' 'Подписанные пакеты предыдущей версии не сохранены.'
	candidate="$state/$previous"
	validate "$candidate" && [ "$version_signed" = "$previous" ] && (cd "$candidate" && sha256sum -c SHA256SUMS) ||
		die 'Saved rollback packages are invalid.' 'Пакеты для отката не прошли проверку.'
	desired=$previous
else
	url="$base/latest/download"
	if [ -n "$version" ]; then url="$base/download/v${version%-r*}"; fi
	say 'Downloading the signed release.' 'Загрузка подписанного релиза.'
	candidate="$temp/candidate"
	packages "$candidate" "$url" family-control ||
		die 'GitHub download failed, signature is invalid or this platform has no compatible build.' 'Ошибка загрузки GitHub, неверная подпись или отсутствует совместимая сборка.'
	desired=$version_signed
	[ -z "$version" ] || [ "$version" = "$desired" ] ||
		die 'Release version mismatch.' 'Версия релиза не совпадает.'
fi

if [ "$current" = "$desired" ] && [ "$(installed_version "$lang")" = "$desired" ]; then
	/usr/sbin/family-control status | jsonfilter -e '@.ok' | grep -qx true ||
		die 'The installed backend is unhealthy.' 'Установленная служба не отвечает.'
	say 'Family Control already installed. LuCI: /cgi-bin/luci/admin/services/family-control' \
		'Family Control уже установлен. LuCI: /cgi-bin/luci/admin/services/family-control'
	exit 0
fi
if [ -n "$current" ]; then
	order=$(apk version -t "$desired" "$current")
	[ "$operation" = rollback ] || [ "$order" != '<' ] ||
		die 'Use rollback to downgrade.' 'Для понижения версии используйте rollback.'
	if ! { validate "$state/$current" && [ "$version_signed" = "$current" ] &&
		(cd "$state/$current" && sha256sum -c SHA256SUMS); } 2>/dev/null; then
		# A stable release can carry signed recovery assets for its predecessor.
		packages "$temp/prior" "$base/download/v${desired%-r*}" "family-control-$current" &&
		[ "$version_signed" = "$current" ] ||
			die 'Cannot authenticate the currently installed packages for recovery.' 'Не удалось проверить пакеты текущей версии для восстановления.'
		mkdir -p "$state/$current"
		cp "$temp/prior/"* "$state/$current/"
	fi
fi
space /tmp 1024 && space "$overlay" 4096 ||
	die 'Not enough space to stage installation and recovery.' 'Недостаточно места для установки и отката.'
backup_config
mkdir -p "$state/$desired"
if [ "$candidate" != "$state/$desired" ]; then cp "$candidate/"* "$state/$desired/"; fi
cp "$temp/release.pub" "$state/release.pub"
say "Installing $desired." "Установка $desired."
# Stock repositories authenticate dependencies normally. The offline APK
# transaction admits only the two previously authenticated local files.
apk add luci-base firewall4 flock ip-tiny jshn ||
	die 'Dependency installation failed. Family Control packages were not changed.' 'Ошибка установки зависимостей. Пакеты Family Control не изменены.'
# Defer terminal interrupts through the paired package write and recovery.
trap '' HUP INT TERM
if restore_packages "$state/$desired" &&
	[ "$(current_version)" = "$desired" ] &&
	[ "$(installed_version "$lang")" = "$desired" ] &&
	/usr/sbin/family-control status | jsonfilter -e '@.ok' | grep -qx true; then
	if [ -n "$current" ] && [ "$current" != "$desired" ]; then printf '%s\n' "$current" > "$state/previous"; fi
	say "Installed $desired. LuCI: /cgi-bin/luci/admin/services/family-control" \
		"Установлена версия $desired. LuCI: /cgi-bin/luci/admin/services/family-control"
	exit 0
fi
say 'Installation failed. Restoring the previous configuration.' 'Ошибка установки. Восстановление прежней конфигурации.' >&2
restore_config || die 'Could not restore the configuration backup.' 'Не удалось восстановить резервную копию.'
if [ -n "$current" ]; then
	restore_packages "$state/$current" && /etc/init.d/family-control restart ||
		die 'Automatic recovery failed. See the saved APKs and settings.' 'Автоматическое восстановление не удалось. Проверьте сохранённые APK и настройки.'
else
	remove || die 'Partial installation remains. Run uninstall after inspecting the APK plan.' 'Осталась частичная установка. Проверьте план APK и выполните uninstall.'
fi
die 'Installation failed. Recovery completed.' 'Установка не удалась. Восстановление завершено.'
