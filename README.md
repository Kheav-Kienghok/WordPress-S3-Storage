# WordPress with uploads on S3

Needs Docker Compose and AWS CLI v2 (configured with `aws configure`).

## 1. Configure

```bash
cp .env.example .env      # set DB_PASSWORD and S3_BUCKET
set -a; source .env; set +a
```

## 2. Create the S3 bucket

```bash
echo "[$AWS_REGION]"   # must be a region code, e.g. ap-southeast-1 (not ap-southeast-1a)

if [ "$AWS_REGION" = "us-east-1" ]; then
  aws s3api create-bucket --bucket "$S3_BUCKET" --region us-east-1
else
  aws s3api create-bucket --bucket "$S3_BUCKET" --region "$AWS_REGION" \
    --create-bucket-configuration LocationConstraint="$AWS_REGION"
fi

# The plugin sets public-read ACLs, so ACLs must be allowed
aws s3api put-bucket-ownership-controls --bucket "$S3_BUCKET" \
  --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerPreferred}]'

aws s3api put-public-access-block --bucket "$S3_BUCKET" \
  --public-access-block-configuration \
  BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

If uploads later fail with AccessDenied, check the account-level Block Public Access settings.

## 3. Add your AWS keys (lab only)

```bash
sed -i "s|^S3_KEY=.*|S3_KEY=$(aws configure get aws_access_key_id)|" .env
sed -i "s|^S3_SECRET=.*|S3_SECRET=$(aws configure get aws_secret_access_key)|" .env
set -a; source .env; set +a
```

If both stay empty, your CLI has no stored key (likely an EC2 instance role). Leave them empty and,
if uploads fail with a credentials error, raise the metadata hop limit:

```bash
aws ec2 modify-instance-metadata-options --instance-id <INSTANCE_ID> \
  --http-endpoint enabled --http-put-response-hop-limit 2 --region <EC2_REGION>
```

This puts your own key inside the container. Limit port 8080 to your IP and never commit `.env`.

## 4. Start and install

```bash
docker compose up -d --build

docker compose run --rm wpcli wp core install --url=http://localhost:8080 \
  --title="My Site" --admin_user=admin --admin_email=you@example.com --prompt=admin_password

docker compose run --rm wpcli wp plugin activate s3-uploads
docker compose run --rm wpcli wp s3-uploads verify
```

On a remote server, replace `localhost` with its IP or domain.

## 5. Test

Upload an image in **Media > Add New** (http://localhost:8080/wp-admin), then:

```bash
aws s3 ls "s3://$S3_BUCKET/uploads/" --recursive
```

The image URL should point to S3.

To copy files uploaded before the plugin was active:

```bash
docker compose run --rm wpcli wp s3-uploads upload-directory wp-content/uploads/ uploads
```

## Cleanup (deletes all data)

```bash
docker compose down -v
aws s3 rm "s3://$S3_BUCKET" --recursive
aws s3api delete-bucket --bucket "$S3_BUCKET"
```
