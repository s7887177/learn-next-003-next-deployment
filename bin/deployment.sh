source "$(dirname "$0")/util.sh"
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

ssh -i artifacts/id_rsa "$USER@$natIP" git 

