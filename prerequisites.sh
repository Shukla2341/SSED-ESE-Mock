#!/usr/bin/env bash
# Sourced by setup-and-deploy.sh on x86-64 Ubuntu.
has() { command -v "$1" >/dev/null 2>&1; }
approve() {
  local reply
  read -rp "$1 Type YES to approve: " reply && [[ $reply == YES ]] || { echo 'Approval not granted. Stopping.'; exit 1; }
}
[[ $(uname -m) == x86_64 ]] || { echo 'Installer requires x86-64 Ubuntu'; exit 1; }
has docker && docker info >/dev/null && docker compose version || {
  echo 'Start Docker Desktop on Windows and enable this Ubuntu distribution in WSL integration.'; exit 1;
}
mp="/mnt/c/Program Files/Multipass/bin/multipass.exe"
[[ -x $mp ]] || { echo 'Windows Multipass CLI unavailable'; exit 1; }
"$mp" list --format json >/dev/null
packages=()
for pair in curl:curl jq:jq ssh:openssh-client ssh-keygen:openssh-client openssl:openssl git:git python3:python3; do
  has "${pair%:*}" || packages+=("${pair#*:}")
done
if (( ${#packages[@]} )); then
  approve "Install missing Ubuntu packages via sudo apt: ${packages[*]}?"
  sudo apt-get update
  sudo apt-get install -y "${packages[@]}"
fi
git --version
jq --version
ssh -V
curl --version | sed -n 1p
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"
missing=()
for name in terraform helm kubectl minikube; do has "$name" || missing+=("$name"); done
if (( ${#missing[@]} )); then
  approve "Download missing CLIs from vendor HTTPS endpoints to ~/.local/bin: ${missing[*]}?"
  tmp=$(mktemp -d)
  for name in "${missing[@]}"; do
    dest="$HOME/.local/bin/$name"
    [[ ! -e "$dest" && ! -L "$dest" ]] || exit 1
    case $name in
      terraform) base=https://releases.hashicorp.com/terraform/1.10.5; file=terraform_1.10.5_linux_amd64.zip; sums=terraform_1.10.5_SHA256SUMS ;;
      helm) base=https://get.helm.sh; file=helm-v3.17.3-linux-amd64.tar.gz; sums=$file.sha256sum ;;
      minikube) base=https://storage.googleapis.com/minikube/releases/latest; file=minikube-linux-amd64; sums=$file.sha256 ;;
      kubectl) base=https://dl.k8s.io/release/$(curl -fsSL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64; file=kubectl; sums=kubectl.sha256 ;;
    esac
    (
      cd "$tmp"
      curl -fsSL --retry 3 "$base/$file" -o "$file"
      curl -fsSL --retry 3 "$base/$sums" -o hashes
      if [[ $name == terraform ]]; then
        grep -F " $file" hashes | sha256sum -c -
        python3 -m zipfile -e "$file" .
        file=terraform
      else
        echo "$(awk 'NR==1{print $1}' hashes)  $file" | sha256sum -c -
        if [[ $name == helm ]]; then tar xzf "$file" linux-amd64/helm; file=linux-amd64/helm; fi
      fi
      install -m 755 "$file" "$dest"
    )
  done
fi
terraform version
terraform version -json | jq -e '.terraform_version | split(".") | (.[0]|tonumber)>1 or ((.[0]|tonumber)==1 and (.[1]|tonumber)>=9)' >/dev/null || { echo 'Terraform 1.9+ required'; exit 1; }
helm version --short
kubectl version --client
minikube version
if ! has node || ! node -e 'process.exit(Number(process.versions.node.split(".")[0])<18?1:0)'; then
  if has node.exe && node.exe -e 'process.exit(Number(process.versions.node.split(".")[0])<18?1:0)'; then
    node() { node.exe "$@"; }
    export -f node
  else
    echo 'Node 18+ required in Ubuntu or on the Windows PATH'; exit 1
  fi
fi
