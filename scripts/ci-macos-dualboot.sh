set -euo pipefail
export HOMEBREW_NO_AUTO_UPDATE=1
brew install dtc llvm lld cmake mtools ninja bison pkgconf rustup blacktop/tap/ipsw unifdef zstd openssl@3 glslang
LLVM_PREFIX="$(brew --prefix llvm)"
LLD_PREFIX="$(brew --prefix lld)"
BISON_PREFIX="$(brew --prefix bison)"
TOOLCHAIN_DIR="$PWD/uefi-toolchain"
mkdir -p "$TOOLCHAIN_DIR"
for name in clang llvm-lib llvm-rc llvm-nm llvm-objcopy; do
  ln -sf "$LLVM_PREFIX/bin/$name" "$TOOLCHAIN_DIR/$name"
done
ln -sf "$LLD_PREFIX/bin/lld-link" "$TOOLCHAIN_DIR/lld-link"
export PATH="$HOME/.cargo/bin:$BISON_PREFIX/bin:$PATH"
export CLANG_BIN="$TOOLCHAIN_DIR/"
export NATIVE_METAL_DIR="$PWD/NativeMetal"
export UNIXNU_NATIVEMETAL_DIR="$PWD/NativeMetal"
rustup toolchain install stable --profile minimal --component rust-src
rustup default stable
git clone --depth 1 --recurse-submodules --shallow-submodules https://github.com/UniXNU/UniXNU-sheng.git device
git clone --depth 1 --recurse-submodules --shallow-submodules https://github.com/UniXNU/UniXNU.git UniXNU
git clone --depth 1 https://github.com/UniXNU/NativeMetal.git NativeMetal
git clone --depth 1 https://github.com/UniXNU/uefi-sheng.git uefi-sheng
git -C uefi-sheng fetch --depth 1 origin f8cd5789f33614fabee0901fbb512b050efbaa58
git -C uefi-sheng checkout --detach f8cd5789f33614fabee0901fbb512b050efbaa58
python3 tools/patch_unixnu_sheng.py device --partition-gib 65 --data-gib 45
cd device
scripts/package.sh --os "$OS_PROFILE" --page-size "$PAGE_SIZE" --ram "$RAM_TARGET" --gpu-backend native --unixnu ../UniXNU --uefi ../uefi-sheng --init-data
cd "$CM_BUILD_DIR"
STOCK_BOOT="device/.cache/firmware/sheng/porting-inputs/boot.img"
if [ ! -f "$STOCK_BOOT" ]; then
  STOCK_BOOT="$(find device/.cache/firmware -name boot.img -print -quit)"
fi
make -C . selector LLVM_BIN="$LLVM_PREFIX/bin" AARCH64_CC="$LLVM_PREFIX/bin/clang"
WORK_DIR="UniXNU/out/sheng/macos-27.3-26C5035r/sheng_macos"
python3 tools/build_dualboot_images.py \
  --boot-dir "$WORK_DIR/boot" \
  --stock-boot "$STOCK_BOOT" \
  --selector firmware/selector/build/selector.bin \
  --output-dir dualboot-images \
  --patch-report "$CM_BUILD_DIR/unixnu-patch.json"
mkdir -p delivery
cp -R dualboot-images/. delivery/
cp "$WORK_DIR/runtime/data.dbr" delivery/installation-data.dbr
sha256sum delivery/* > delivery/SHA256SUMS.txt
