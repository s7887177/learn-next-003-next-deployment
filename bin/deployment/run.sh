set -a
source ~/.bashrc
source .env
PM2_LOG_DATA_FORMAT="YYYY-MM-DD HH:mm:ss"
set +a

npm install -g pm2

echo $WORKING_DIR
echo $GIT_REPO_URL

if [ ! -d $WORKING_DIR ]; then
    git clone $GIT_REPO_URL
fi
cd $WORKING_DIR
git pull
npm install
# npm run build
if pm2 jlist | jq -e '.[] | select(.name=="next-app")' > /dev/null; then
    pm2 restart next-app
else
    pm2 start --name "next-app" npm -- run production
fi