#!/usr/bin/env bash
set -euo pipefail
: "${TEMPLATE_ID:?}" "${IMAGE_ID:?}" "${RG:?}" "${GALLERY:?}" "${DEFINITION:?}" "${VERSION:?}"
# Allow time for newly created managed identity RBAC to propagate.
sleep 60
az resource invoke-action --ids "$TEMPLATE_ID" --action Run --api-version 2023-07-01 --only-show-errors -o none
# Some CLI/API versions return before replication completes.
for ((i=0; i<240; i++)); do
    status=$(az resource show --ids "$TEMPLATE_ID" --api-version 2023-07-01 --query properties.lastRunStatus.runState -o tsv)
    echo "Image build: $DEFINITION $status"
    case "$status" in
      Succeeded)
        actual=$(az sig image-version show -g "$RG" --gallery-name "$GALLERY" --gallery-image-definition "$DEFINITION" --gallery-image-version "$VERSION" --query id -o tsv)
        test "${actual,,}" = "${IMAGE_ID,,}"
        exit 0 ;;
      Failed|Canceled|Cancelled)
        az resource show --ids "$TEMPLATE_ID" --api-version 2023-07-01 --query properties.lastRunStatus -o json
        exit 1 ;;
    esac
    sleep 30
done
echo 'Image build timeout' >&2
exit 1

