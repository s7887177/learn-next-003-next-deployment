get_artifact() {
    if [ ! -d artifacts ]; then
        return 1
    fi
    if [ ! -f "artifacts/$1" ]; then
        return 1
    fi
    echo $(cat artifacts/$1)
}

# usage: set_artifact <key> <value>
set_artifact() {
    mkdir -p artifacts
    echo "$2" > "artifacts/$1"
}

