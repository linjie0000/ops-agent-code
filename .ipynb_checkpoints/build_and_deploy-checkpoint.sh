#!/bin/bash
# 数据流转：执行代码 -> 打包 Docker 镜像 -> 推送 Harbor -> 修改 K8s YAML -> 提交 Git

# 确保脚本里有 pytest 检查
pytest test/ || { echo "测试失败，终止发布"; exit 1; }

# 1. 基础配置 (请根据你的实际情况修改路径和变量)
HARBOR_URL="localhost:5000"
IMAGE_NAME="ops-agent"
PROJECT="mlops"
TAG=$(git rev-parse --short HEAD || date +%s)
FULL_IMAGE="$HARBOR_URL/$PROJECT/$IMAGE_NAME:$TAG" 
MANIFEST_REPO_PATH="../ops-agent-manifests" # 部署配置仓库的相对或绝对路径

# 2. 获取 Git 提交的短哈希值作为 Image Tag
# 如果不在 git 仓库里，直接用时间戳代替，例如：TAG=$(date +%s)
TAG=$(git rev-parse --short HEAD 2>/dev/null || date +%Y%m%d%H%M%S)
FULL_IMAGE_NAME="$HARBOR_URL/$PROJECT/$IMAGE_NAME:$TAG"

echo "=================================================="
echo "🚀 开始构建镜像: $FULL_IMAGE_NAME"
echo "=================================================="

# 3. CI 阶段：构建并推送镜像
docker build -t $FULL_IMAGE_NAME -f Dockerfile.agent .
if [ $? -ne 0 ]; then
    echo "❌ 镜像构建失败，退出流程。"
    exit 1
fi

echo "📤 推送镜像到 Harbor..."
docker push $FULL_IMAGE_NAME
if [ $? -ne 0 ]; then
    echo "❌ 镜像推送失败，请检查网络或 Harbor 登录状态。"
    exit 1
fi

# 4. CD 阶段：修改 K8s 部署清单
echo "=================================================="
echo "📝 更新部署清单镜像版本..."
echo "=================================================="

if [ ! -d "$MANIFEST_REPO_PATH/apps" ]; then
    echo "❌ 找不到配置仓库路径: $MANIFEST_REPO_PATH"
    exit 1
fi

cd "$MANIFEST_REPO_PATH/apps"

# 数据流转：使用 sed 将 05-agent.yaml 中的 image 行替换为刚刚构建的最新 Tag
# 注意：Mac 和 Linux 的 sed 语法不同，这里给出 Linux/Git Bash 适用的语法
sed -i "s|image: .*|image: $FULL_IMAGE|g" ./agent/05-agent.yaml

# 5. 提交并推送到 Git 仓库 (触发 GitOps)
git add agent/05-agent.yaml
git commit -m "chore(deploy): update ops-agent image to $TAG"
git push origin main

# 6. ❌ 删掉之前的 kubectl apply，交给 ArgoCD 去做！
# echo "🔄 将配置应用到 K8s 集群..."  <-- 删掉
# kubectl apply -f 05-agent.yaml      <-- 删掉

echo "✅ 代码已推送至 Git 仓库，请稍候查看 ArgoCD 自动同步状态。"