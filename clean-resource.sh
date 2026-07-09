aws-nuke run --config nuke-config.yml \
  --exclude IAMUser --exclude IAMRole --exclude IAMPolicy \
  --exclude IAMUserPolicyAttachment --exclude IAMRolePolicyAttachment \
  --exclude IAMInstanceProfile --exclude IAMInstanceProfileRole \
  --exclude IAMLoginProfile --exclude IAMUserAccessKey --exclude IAMVirtualMFADevice \
  --exclude IAMGroup --exclude IAMUserGroupAttachment \
  --exclude IAMGroupPolicyAttachment --exclude IAMUserMFADevice \
  --no-dry-run
