source "$(dirname "$0")/util.sh"
source "$(dirname "$0")/deployment/config.sh"


# ensure git init
if [ ! -d .git ]; then
    git init
    git branch -M main
fi

# ensure gh repo created
GIT_REPO_URL=$(git config --get remote.origin.url)
if [[ -z $GIT_REPO_URL ]]; then
    gh repo create --public --source=. --remote=origin $GIT_REPO_NAME
    GIT_REPO_URL=$(git config --get remote.origin.url)
fi

mkdir -p artifacts

if [ ! -f artifacts/id_rsa.pub ]; then
    ssh-keygen -f artifacts/id_rsa -t rsa -q -N ""
fi
public_key=$(cat "artifacts/id_rsa.pub")

if [ ! -f artifacts/instance_name ]; then
    default_instance_name=ubuntu
    existing_names=$(gcloud compute instances list --format="value(name)")

    instance_name="$default_instance_name"
    suffix=1

    while echo "$existing_names" | grep -qw "$instance_name"; do
        instance_name="${default_instance_name}-${suffix}"
        suffix=$((suffix + 1))
    done

    gcloud compute instances create \
        --machine-type=e2-standard-2 \
        --metadata ssh-keys="$USER:$public_key" \
        --metadata startup-script="$(cat bin/deployment/bootstrap.sh)"\
        $instance_name
    if [ $? != 0 ]; then
        exit 0
    fi

    echo "$instance_name" > artifacts/instance_name
else
    instance_name=$(cat artifacts/instance_name)
fi
echo "Using $instance_name"

gcloud compute instances describe $instance_name --format=json > artifacts/describe.json

natIP=$(jq -r .networkInterfaces[0].accessConfigs[0].natIP artifacts/describe.json)
ssh-keyscan "$natIP" >> ~/.ssh/known_hosts

if ! ssh -o BatchMode=yes -i artifacts/id_rsa $USER@$natIP exit; then
    echo "SSH connection failed."
    exit $?
fi
echo "SSH connection successful."

echo "WORKING_DIR=$GIT_REPO_NAME" > ./artifacts/.env
echo "GIT_REPO_URL=$GIT_REPO_URL" >> ./artifacts/.env
scp -i artifacts/id_rsa ./artifacts/.env "$USER@$natIP:~"
scp -i artifacts/id_rsa ./bin/deployment/run.sh "$USER@$natIP:~"

ssh -i artifacts/id_rsa "$USER@$natIP" ./run.sh

