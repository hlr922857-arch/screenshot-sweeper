#!/usr/bin/env bash
# 把 testshots/ 里的仿真截图复制到 import/，并写入拍摄日期。
# 用途：导入模拟器相册后，"含取件码/验证码且超 2 天" 的已失效规则才有素材可测。
# 用法：./scripts/make-import.sh            # 默认：距今 20 天
#       ./scripts/make-import.sh 3          # 距今 3 天
set -euo pipefail

cd "$(dirname "$0")/.."
DAYS="${1:-20}"
rm -rf import && mkdir -p import

python3 - "$DAYS" <<'PY'
import sys, os, shutil, datetime
from PIL import Image

days = int(sys.argv[1])
stamp = datetime.datetime.now() - datetime.timedelta(days=days)

for name in sorted(os.listdir("testshots")):
    if not name.lower().endswith(".png"):
        continue
    src, dst = os.path.join("testshots", name), os.path.join("import", name)
    shutil.copyfile(src, dst)
    im = Image.open(dst).convert("RGBA")
    exif = Image.Exif()
    exif[36867] = stamp.strftime("%Y:%m:%d %H:%M:%S")  # DateTimeOriginal
    exif[306] = stamp.strftime("%Y:%m:%d %H:%M:%S")    # DateTime
    im.save(dst, exif=exif)
print(f"import/: {len(os.listdir('import'))} 张，拍摄日期 {stamp:%Y-%m-%d %H:%M}")
PY

echo "下一步：xcrun simctl addmedia booted import/*.png"
