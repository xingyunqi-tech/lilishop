#!/usr/bin/env bash
set -euo pipefail

DEPLOY_PATH="${DEPLOY_PATH:?}"
SRC_DIR="$DEPLOY_PATH/src"
MAVEN_IMAGE="maven:3.9-eclipse-temurin-21"

cd "$DEPLOY_PATH"
mkdir -p app mysql-init .m2 www/buyer www/seller www/manager www/im www/h5

if [ ! -d data/mysql/mysql ] && [ -z "$(ls -A mysql-init)" ]; then
  echo "mysql-init 为空且数据库尚未初始化，请先把建库 SQL 放入 $DEPLOY_PATH/mysql-init"
  exit 1
fi

docker run --rm \
  -v "$SRC_DIR:/src" \
  -v "$DEPLOY_PATH/.m2:/root/.m2" \
  -w /src \
  "$MAVEN_IMAGE" \
  mvn -B -ntp -s deploy/maven/settings.xml package -DskipTests

for module in buyer-api manager-api im-api; do
  jar="$(find "$SRC_DIR/$module/target" -maxdepth 1 -type f -name "$module-*.jar" \
    ! -name "*-sources.jar" ! -name "*-javadoc.jar" ! -name "*-tests.jar" ! -name "*-plain.jar" | head -n 1)"
  test -n "$jar"
  cp "$jar" "app/$module.jar.new"
  mv -f "app/$module.jar.new" "app/$module.jar"
done

cp "$SRC_DIR/deploy/docker-compose.yml" docker-compose.yml
mkdir -p nginx mysql
cp "$SRC_DIR/deploy/nginx/lilishop.conf" nginx/lilishop.conf
cp "$SRC_DIR/deploy/mysql/my.cnf" mysql/my.cnf

docker compose up -d --remove-orphans
docker compose restart buyer-api manager-api im-api nginx
