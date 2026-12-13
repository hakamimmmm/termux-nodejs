#!/usr/bin/env bash
# Cloud Mining Toolkit - safe Linux preparation and diagnostics
# Version: 1.0.0
# This script does NOT install/run a cryptocurrency miner, scan public networks,
# alter firewall rules, create persistence, or access third-party machines.

set -Eeuo pipefail
IFS=$'\n\t'

APP_NAME="Cloud Mining Toolkit"
APP_VERSION="1.0.0"
WALLET_ADDRESS="bc1qdrks9zlmzx0vgf4qvwkw3xha62c46f66g6l44d"
INSTALL_TOOLS=0
ASSUME_YES=0
REPORT_FILE=""
CHECK_COMMANDS=()

RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; BLUE=$'\033[34m'; RESET=$'\033[0m'

log()  { printf '%s[%s]%s %s\n' "$BLUE" "INFO" "$RESET" "$*"; }
ok()   { printf '%s[%s]%s %s\n' "$GREEN" " OK " "$RESET" "$*"; }
warn() { printf '%s[%s]%s %s\n' "$YELLOW" "WARN" "$RESET" "$*"; }
err()  { printf '%s[%s]%s %s\n' "$RED" "ERR " "$RESET" "$*" >&2; }
die()  { err "$*"; exit 1; }

on_error() {
  local rc=$?
  err "توقف التنفيذ عند السطر ${BASH_LINENO[0]:-unknown} (رمز الخروج: $rc)."
  err "راجع الرسائل السابقة؛ لم يتم تشغيل أي برنامج تعدين بواسطة هذا الشل."
  exit "$rc"
}
trap on_error ERR

usage() {
  cat <<USAGE
$APP_NAME v$APP_VERSION
أداة تجهيز وتشخيص Linux للسحابة والعتاد المرتبط بالتعدين.

الاستخدام:
  bash cloud-mining-toolkit.sh [options]

الخيارات:
  --doctor             فحص النظام والسحابة والعتاد (الافتراضي).
  --install-tools      تثبيت حزمة أدوات الإدارة والتشخيص الآمنة.
  --check-cmd NAME     فحص أمر معروف؛ يمكن تكرار الخيار.
  --report FILE        حفظ تقرير التشخيص في ملف محدد.
  --yes                عدم طلب تأكيد تفاعلي عند تثبيت الأدوات.
  --wallet             عرض عنوان محفظة الاستلام المضمّن.
  -h, --help           عرض هذه المساعدة.

أمثلة:
  bash cloud-mining-toolkit.sh --doctor
  sudo bash cloud-mining-toolkit.sh --install-tools
  sudo bash cloud-mining-toolkit.sh --install-tools --yes --report ./cloud-report.txt
  bash cloud-mining-toolkit.sh --check-cmd jq --check-cmd lscpu

حدود السلامة:
  - لا يثبت أو يشغّل مُعدّن عملات رقمية.
  - لا يفحص عناوين IP عامة أو يتصل بأجهزة لا تملكها.
  - لا يغيّر قواعد الجدار الناري أو إعدادات SSH أو صلاحيات الحسابات.
  - Google Cloud يتطلب موافقة كتابية مسبقة من Google قبل تعدين العملات المشفرة.
USAGE
}

need_cmd() { command -v "$1" >/dev/null 2>&1; }

read_os_release() {
  OS_ID="unknown"; OS_NAME="Unknown Linux"; OS_VERSION="unknown"; OS_PRETTY="Unknown Linux"
  if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    OS_ID="${ID:-unknown}"
    OS_NAME="${NAME:-Unknown Linux}"
    OS_VERSION="${VERSION_ID:-unknown}"
    OS_PRETTY="${PRETTY_NAME:-$OS_NAME}"
  fi
}

detect_pkg_manager() {
  PKG_MANAGER="none"
  if need_cmd apt-get; then PKG_MANAGER="apt-get"
  elif need_cmd dnf; then PKG_MANAGER="dnf"
  elif need_cmd yum; then PKG_MANAGER="yum"
  elif need_cmd zypper; then PKG_MANAGER="zypper"
  elif need_cmd pacman; then PKG_MANAGER="pacman"
  elif need_cmd apk; then PKG_MANAGER="apk"
  fi
}

run_root() {
  if (( EUID == 0 )); then
    "$@"
  elif need_cmd sudo; then
    sudo "$@"
  else
    die "هذه الخطوة تحتاج صلاحيات root أو sudo. أعد التشغيل باستخدام sudo."
  fi
}

wait_for_apt_locks() {
  # apt's own lock timeout is used where supported; this loop is a fallback.
  local i
  for i in {1..60}; do
    if ! fuser /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock /var/cache/apt/archives/lock >/dev/null 2>&1; then
      return 0
    fi
    sleep 2
  done
  warn "ما زال مدير APT مشغولًا؛ سيحاول apt-get استخدام مهلة القفل الخاصة به."
}

install_packages() {
  local packages=()
  case "$PKG_MANAGER" in
    apt-get)
      packages=(ca-certificates curl wget git jq gnupg lsb-release unzip xz-utils zip p7zip-full \
        coreutils findutils grep sed gawk procps util-linux pciutils usbutils lshw dmidecode \
        smartmontools htop tmux screen sysstat iotop ncdu rsync python3 python3-venv \
        python3-pip build-essential pkg-config make gcc g++ cmake dnsutils net-tools)
      ;;
    dnf|yum)
      packages=(ca-certificates curl wget git jq gnupg2 unzip xz zip p7zip p7zip-plugins \
        coreutils findutils grep sed gawk procps-ng util-linux pciutils usbutils lshw dmidecode \
        smartmontools htop tmux screen sysstat iotop ncdu rsync python3 python3-pip \
        pkgconf-pkg-config make gcc gcc-c++ cmake bind-utils iproute)
      ;;
    zypper)
      packages=(ca-certificates curl wget git jq gpg2 lsb-release unzip xz zip p7zip \
        coreutils findutils grep sed gawk procps util-linux pciutils usbutils lshw dmidecode \
        smartmontools htop tmux screen sysstat iotop ncdu rsync python3 python3-pip \
        pkg-config make gcc gcc-c++ cmake bind-utils net-tools)
      ;;
    pacman)
      packages=(ca-certificates curl wget git jq gnupg unzip xz zip p7zip \
        coreutils findutils grep sed gawk procps-ng util-linux pciutils usbutils lshw dmidecode \
        smartmontools htop tmux screen sysstat iotop ncdu rsync python python-pip \
        base-devel pkgconf cmake bind)
      ;;
    apk)
      packages=(ca-certificates curl wget git jq gnupg unzip xz zip p7zip \
        coreutils findutils grep sed gawk procps util-linux pciutils usbutils lshw dmidecode \
        smartmontools htop tmux screen sysstat iotop ncdu rsync python3 py3-pip \
        build-base pkgconf cmake bind-tools iproute2)
      ;;
    *) die "لم أجد مدير حزم مدعومًا (APT/DNF/YUM/Zypper/Pacman/APK). لم أجرّب تنزيل ملفات تثبيت عشوائية." ;;
  esac

  log "مدير الحزم المكتشف: $PKG_MANAGER"
  # Try one efficient batch first. If a distribution lacks an optional package,
  # retry each package separately so one unavailable name does not block all tools.
  local batch_ok=0 pkg
  case "$PKG_MANAGER" in
    apt-get)
      wait_for_apt_locks
      run_root apt-get -o DPkg::Lock::Timeout=120 update
      if run_root apt-get -o DPkg::Lock::Timeout=120 install -y --no-install-recommends "${packages[@]}"; then batch_ok=1; fi
      ;;
    dnf) if run_root dnf install -y "${packages[@]}"; then batch_ok=1; fi ;;
    yum) if run_root yum install -y "${packages[@]}"; then batch_ok=1; fi ;;
    zypper)
      run_root zypper --non-interactive refresh
      if run_root zypper --non-interactive install --no-recommends "${packages[@]}"; then batch_ok=1; fi
      ;;
    pacman) if run_root pacman -Sy --needed --noconfirm "${packages[@]}"; then batch_ok=1; fi ;;
    apk)
      run_root apk update
      if run_root apk add --no-cache "${packages[@]}"; then batch_ok=1; fi
      ;;
  esac
  if (( ! batch_ok )); then
    warn "تعذر تثبيت الدفعة كاملة؛ سأحاول الحزم واحدة تلو الأخرى لتجاوز الحزم غير المتاحة."
    for pkg in "${packages[@]}"; do
      case "$PKG_MANAGER" in
        apt-get) run_root apt-get -o DPkg::Lock::Timeout=120 install -y --no-install-recommends "$pkg" || warn "الحزمة غير متاحة أو تعذر تثبيتها: $pkg" ;;
        dnf) run_root dnf install -y "$pkg" || warn "الحزمة غير متاحة أو تعذر تثبيتها: $pkg" ;;
        yum) run_root yum install -y "$pkg" || warn "الحزمة غير متاحة أو تعذر تثبيتها: $pkg" ;;
        zypper) run_root zypper --non-interactive install --no-recommends "$pkg" || warn "الحزمة غير متاحة أو تعذر تثبيتها: $pkg" ;;
        pacman) run_root pacman -S --needed --noconfirm "$pkg" || warn "الحزمة غير متاحة أو تعذر تثبيتها: $pkg" ;;
        apk) run_root apk add --no-cache "$pkg" || warn "الحزمة غير متاحة أو تعذر تثبيتها: $pkg" ;;
      esac
    done
  fi
  ok "انتهت محاولة تجهيز أدوات التشخيص من مستودعات التوزيعة الرسمية؛ راجع التحذيرات إن ظهرت."
}

package_for_command() {
  case "$1" in
    curl) printf '%s' 'curl' ;;
    wget) printf '%s' 'wget' ;;
    jq) printf '%s' 'jq' ;;
    git) printf '%s' 'git' ;;
    lscpu) printf '%s' 'util-linux' ;;
    lsblk|blkid|findmnt) printf '%s' 'util-linux' ;;
    lspci) printf '%s' 'pciutils' ;;
    lsusb) printf '%s' 'usbutils' ;;
    lshw) printf '%s' 'lshw' ;;
    dmidecode) printf '%s' 'dmidecode' ;;
    smartctl) printf '%s' 'smartmontools' ;;
    htop) printf '%s' 'htop' ;;
    tmux) printf '%s' 'tmux' ;;
    screen) printf '%s' 'screen' ;;
    iostat|mpstat|sar) printf '%s' 'sysstat' ;;
    python3) printf '%s' 'python3' ;;
    pip3) printf '%s' 'python3-pip' ;;
    make|gcc|g++) printf '%s' 'build-essential' ;;
    cmake) printf '%s' 'cmake' ;;
    *) return 1 ;;
  esac
}

check_command() {
  local cmd="$1"
  if need_cmd "$cmd"; then
    ok "الأمر متوفر: $cmd ($(command -v "$cmd"))"
    return 0
  fi
  warn "الأمر غير موجود: $cmd"
  local pkg
  if ! pkg="$(package_for_command "$cmd")"; then
    warn "لا توجد خريطة تثبيت موثوقة لهذا الاسم؛ لن أخمّن اسم حزمة أو أنفذ تنزيلًا عشوائيًا."
    return 1
  fi
  if (( INSTALL_TOOLS )); then
    log "محاولة تثبيت الحزمة المعروفة '$pkg' للأمر '$cmd'."
    case "$PKG_MANAGER" in
      apt-get) run_root apt-get -o DPkg::Lock::Timeout=120 install -y --no-install-recommends "$pkg" ;;
      dnf) run_root dnf install -y "$pkg" ;;
      yum) run_root yum install -y "$pkg" ;;
      zypper) run_root zypper --non-interactive install "$pkg" ;;
      pacman) run_root pacman -S --needed --noconfirm "$pkg" ;;
      apk) run_root apk add --no-cache "$pkg" ;;
      *) warn "لا يوجد مدير حزم مدعوم للتثبيت."; return 1 ;;
    esac
    if need_cmd "$cmd"; then ok "تم توفير الأمر: $cmd"; else warn "ثبتت الحزمة لكن الأمر '$cmd' لم يظهر؛ قد يختلف اسم الملف التنفيذي."; fi
  else
    log "أعد التشغيل مع --install-tools لمحاولة تثبيت الأدوات المعروفة من المستودعات الرسمية."
  fi
}

metadata_get() {
  # Read-only metadata probes with short timeouts. No credentials are requested or printed.
  local provider=""
  if need_cmd curl; then
    if curl -fsS --connect-timeout 1 --max-time 2 -H 'Metadata-Flavor: Google' \
      'http://metadata.google.internal/computeMetadata/v1/instance/id' >/dev/null 2>&1; then
      provider="Google Cloud"
    elif curl -fsS --connect-timeout 1 --max-time 2 -H 'Metadata: true' \
      'http://169.254.169.254/metadata/instance?api-version=2021-02-01' >/dev/null 2>&1; then
      provider="Microsoft Azure"
    else
      local token
      token="$(curl -fsS --connect-timeout 1 --max-time 2 -X PUT \
        -H 'X-aws-ec2-metadata-token-ttl-seconds: 60' \
        'http://169.254.169.254/latest/api/token' 2>/dev/null || true)"
      if [[ -n "$token" ]] && curl -fsS --connect-timeout 1 --max-time 2 \
        -H "X-aws-ec2-metadata-token: $token" \
        'http://169.254.169.254/latest/meta-data/instance-id' >/dev/null 2>&1; then
        provider="Amazon Web Services"
      fi
      unset token
    fi
  fi
  if [[ -z "$provider" ]]; then
    local dmi=""
    if [[ -r /sys/class/dmi/id/sys_vendor ]]; then dmi="$(< /sys/class/dmi/id/sys_vendor)"; fi
    case "$dmi" in
      *Google*) provider="Google Cloud (DMI indication; metadata not confirmed)" ;;
      *Amazon*) provider="AWS (DMI indication; metadata not confirmed)" ;;
      *Microsoft*) provider="Microsoft/Azure (DMI indication; metadata not confirmed)" ;;
      *OpenStack*) provider="OpenStack (DMI indication; metadata not confirmed)" ;;
      *) provider="غير معروف / خادم خاص أو محلي" ;;
    esac
  fi
  printf '%s' "$provider"
}

human_mem() {
  if need_cmd awk && [[ -r /proc/meminfo ]]; then
    awk '/MemTotal:/ {printf "%.1f GiB", $2/1048576}' /proc/meminfo
  else printf 'غير معروف'; fi
}

cpu_summary() {
  if need_cmd lscpu; then
    lscpu 2>/dev/null | awk -F: '/^Model name:/ {sub(/^[ \t]+/,"",$2); model=$2} /^CPU\(s\):/ {sub(/^[ \t]+/,"",$2); cpus=$2} END {printf "%s | Logical CPUs: %s", (model?model:"Unknown CPU"), (cpus?cpus:"?")}'
  else
    printf 'CPU cores: %s' "$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf '?')"
  fi
}

disk_summary() {
  if need_cmd df; then df -hP / 2>/dev/null | awk 'NR==2 {printf "%s used of %s (%s available)", $3,$2,$4}'; else printf 'غير معروف'; fi
}

gpu_summary() {
  local found=0
  if need_cmd nvidia-smi; then
    nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>/dev/null || true
    found=1
  fi
  if (( ! found )) && need_cmd lspci; then
    local rows
    rows="$(lspci 2>/dev/null | grep -Ei 'VGA compatible controller|3D controller|Display controller' || true)"
    if [[ -n "$rows" ]]; then printf '%s\n' "$rows"; found=1; fi
  fi
  if (( ! found )); then printf 'لم يتم اكتشاف GPU عبر الأدوات المتاحة (قد تحتاج pciutils أو تعريفات الشركة).'; fi
}

wallet_status() {
  # Validate witness address encoding and checksum when Python 3 is available.
  if need_cmd python3; then
    python3 - "$WALLET_ADDRESS" <<'PYWALLET'
import sys
addr = sys.argv[1].strip()
charset = "qpzry9x8gf2tvdw0s3jn54khce6mua7l"
gen = (0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3)
def polymod(values):
    chk = 1
    for value in values:
        top = chk >> 25
        chk = ((chk & 0x1ffffff) << 5) ^ value
        for i, item in enumerate(gen):
            if (top >> i) & 1:
                chk ^= item
    return chk
def convertbits(data, frombits, tobits, pad=False):
    acc = bits = 0
    out = []
    maxv = (1 << tobits) - 1
    for value in data:
        if value < 0 or value >> frombits:
            raise ValueError("invalid data value")
        acc = (acc << frombits) | value
        bits += frombits
        while bits >= tobits:
            bits -= tobits
            out.append((acc >> bits) & maxv)
    if pad:
        if bits:
            out.append((acc << (tobits - bits)) & maxv)
    elif bits >= frombits or ((acc << (tobits - bits)) & maxv):
        raise ValueError("invalid padding")
    return out
try:
    if not (8 <= len(addr) <= 90) or addr.lower() != addr and addr.upper() != addr:
        raise ValueError("invalid length or mixed case")
    addr = addr.lower()
    pos = addr.rfind("1")
    if pos < 1 or pos + 7 > len(addr):
        raise ValueError("invalid separator")
    hrp = addr[:pos]
    data = [charset.index(c) for c in addr[pos + 1:]]
    expanded = [ord(c) >> 5 for c in hrp] + [0] + [ord(c) & 31 for c in hrp]
    check = polymod(expanded + data)
    if hrp != "bc" or not data:
        raise ValueError("not a Bitcoin mainnet address")
    version = data[0]
    if version > 16:
        raise ValueError("invalid witness version")
    expected = 1 if version == 0 else 0x2bc830a3
    if check != expected:
        raise ValueError("checksum mismatch")
    program = convertbits(data[1:-6], 5, 8, False)
    if not (2 <= len(program) <= 40):
        raise ValueError("invalid witness program length")
    if version == 0 and len(program) not in (20, 32):
        raise ValueError("invalid v0 witness program length")
    print("صحيح: عنوان Bitcoin mainnet واجتاز فحص Bech32/Bech32m وchecksum.")
except Exception as exc:
    print("غير متحقق: " + str(exc) + ". راجع العنوان في محفظتك.")
PYWALLET
  elif [[ "$WALLET_ADDRESS" =~ ^bc1[ac-hj-np-z02-9]{11,71}$ ]]; then
    printf 'الشكل النصي مقبول مبدئيًا، لكن Python 3 غير متوفر للتحقق من checksum.'
  else
    printf 'تنبيه: صيغة العنوان لا تجتاز فحص الشكل المبدئي؛ تحقق منه في محفظتك.'
  fi
}

run_doctor() {
  read_os_release
  detect_pkg_manager
  local cloud container_status arch kernel virt
  cloud="$(metadata_get)"
  arch="$(uname -m 2>/dev/null || printf unknown)"
  kernel="$(uname -r 2>/dev/null || printf unknown)"
  virt="غير معروف"
  if need_cmd systemd-detect-virt; then virt="$(systemd-detect-virt 2>/dev/null || printf none)"; fi
  container_status="لا"
  if [[ -e /.dockerenv ]] || grep -qaE '(docker|containerd|kubepods|lxc)' /proc/1/cgroup 2>/dev/null; then container_status="نعم/محتمل"; fi

  {
    printf '\n%s\n' '========== CLOUD MINING TOOLKIT REPORT =========='
    printf 'Version: %s\nDate (UTC): %s\n' "$APP_VERSION" "$(date -u '+%Y-%m-%d %H:%M:%S' 2>/dev/null || printf unknown)"
    printf '\n[OPERATING SYSTEM]\nOS: %s\nID: %s\nVersion: %s\nKernel: %s\nArchitecture: %s\n' "$OS_PRETTY" "$OS_ID" "$OS_VERSION" "$kernel" "$arch"
    printf 'Package manager: %s\n' "$PKG_MANAGER"
    printf '\n[CLOUD / VIRTUALIZATION]\nProvider: %s\nVirtualization: %s\nContainer: %s\n' "$cloud" "$virt" "$container_status"
    printf '\n[HARDWARE]\nCPU: %s\nMemory: %s\nRoot filesystem: %s\nGPU devices:\n%s\n' "$(cpu_summary)" "$(human_mem)" "$(disk_summary)" "$(gpu_summary)"
    printf '\n[BITCOIN WALLET]\nAddress: %s\nValidation: %s\n' "$WALLET_ADDRESS" "$(wallet_status)"
    printf '\n[MINING READINESS]\n'
    if [[ "$cloud" == Google* ]]; then
      printf '%s\n' 'BLOCKED BY POLICY: Google Cloud Terms require prior written approval from Google for cryptocurrency mining. This tool will not start or install a miner.'
    else
      printf '%s\n' 'No miner is installed or started by this tool. Bitcoin SHA-256 mining generally requires dedicated ASIC hardware; CPU/GPU cloud instances are not competitive.'
    fi
    printf '\n[SECURITY]\nNo public IP scanning, no third-party device access, no hidden persistence, no firewall weakening, and no credential collection were performed.\n'
    printf '%s\n' '================================================='
  } | tee /tmp/cloud-mining-toolkit-report.$$ 

  if [[ -n "$REPORT_FILE" ]]; then
    if [[ -e "$REPORT_FILE" ]]; then die "ملف التقرير موجود بالفعل: $REPORT_FILE (لن أستبدله)."; fi
    cp /tmp/cloud-mining-toolkit-report.$$ "$REPORT_FILE"
    chmod 600 "$REPORT_FILE" 2>/dev/null || true
    ok "حُفظ التقرير في: $REPORT_FILE"
  fi
  rm -f /tmp/cloud-mining-toolkit-report.$$

  if [[ "$cloud" == Google* ]]; then
    warn "تم اكتشاف Google Cloud أو مؤشر عليه؛ لا تشغّل التعدين دون موافقة كتابية مسبقة من Google."
  fi
  if [[ "$WALLET_ADDRESS" == *"" ]]; then :; fi
}

main() {
  while (($#)); do
    case "$1" in
      --doctor) shift ;;
      --install-tools) INSTALL_TOOLS=1; shift ;;
      --yes) ASSUME_YES=1; shift ;;
      --wallet) printf '%s\n' "$WALLET_ADDRESS"; exit 0 ;;
      --report)
        (($# >= 2)) || die "الخيار --report يحتاج مسار ملف."
        REPORT_FILE="$2"; shift 2 ;;
      --check-cmd)
        (($# >= 2)) || die "الخيار --check-cmd يحتاج اسم أمر."
        CHECK_COMMANDS+=("$2"); shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) die "خيار غير معروف: $1 (استخدم --help)." ;;
    esac
  done

  read_os_release
  detect_pkg_manager
  printf '\n%s v%s\n' "$APP_NAME" "$APP_VERSION"
  log "النظام: $OS_PRETTY | مدير الحزم: $PKG_MANAGER"

  if (( INSTALL_TOOLS )); then
    if (( ! ASSUME_YES )) && [[ -t 0 ]]; then
      printf 'سيتم تثبيت أدوات نظام من مستودعات التوزيعة الرسمية. متابعة؟ [y/N] '
      local answer; read -r answer
      [[ "$answer" =~ ^[Yy]$ ]] || die "ألغى المستخدم التثبيت."
    elif (( ! ASSUME_YES )) && [[ ! -t 0 ]]; then
      die "التثبيت غير التفاعلي يتطلب --yes صراحةً."
    fi
    install_packages
  fi

  local failed=0 cmd
  for cmd in "${CHECK_COMMANDS[@]}"; do check_command "$cmd" || failed=1; done
  run_doctor
  if (( failed )); then warn "بعض الأوامر المطلوبة لم تتوفر؛ راجع التقرير."; fi
}

main "$@"
