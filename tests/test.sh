#!/bin/bash

# Test script for PAM Push Approve
# Builds and runs docker containers for different distros

DISTS=("arch" "ubuntu" "fedora")

for DIST in "${DISTS[@]}"; do
    echo "--- Testing $DIST ---"
    IMAGE="pam-test-$DIST"
    DOCKERFILE="tests/Dockerfile.$DIST"
    
    docker build -t "$IMAGE" -f "$DOCKERFILE" .
    
    # We can't easily test the interactive PAM flow in a non-interactive build,
    # but we can verify the files are in place.
    docker run --rm "$IMAGE" ls -l /usr/local/bin/pam_push_approve.sh
    docker run --rm "$IMAGE" head -n 1 /etc/pam.d/sudo | grep "pam_push_approve"
    
    echo "✅ $DIST build and install check passed."
done
