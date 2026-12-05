import json, hashlib, hmac, base64, urllib.request, boto3
from datetime import datetime, timezone

def lambda_handler(event, context):
    sm = boto3.client('secretsmanager')
    creds = json.loads(sm.get_secret_value(SecretId='ops-agent/backup-webhook')['SecretString'])
    url, secret = creds['webhookUrl'], creds['webhookSecret']

    detail = event.get('detail', {})
    account = event.get('account', '?')  # job's account is top-level, not in detail
    detail_type = event.get('detail-type', '?')
    payload = json.dumps({
        'eventType': 'incident',
        'incidentId': detail.get('backupJobId') or detail.get('copyJobId') or 'unknown',
        'action': 'created',
        'priority': 'HIGH',
        'title': f"AWS Backup {detail.get('state','FAILED')} - {detail.get('statusMessage','')[:100]}",
        'description': f"Event: {detail_type}\nAccount: {account}\nRegion: {event.get('region','?')}\nResource: {detail.get('resourceArn','?')}\nVault: {detail.get('backupVaultName','?')}\nMessage: {detail.get('statusMessage','?')}",
        'timestamp': datetime.now(timezone.utc).isoformat(),
        'service': 'aws.backup',
        'data': {**detail, 'account': account, 'region': event.get('region'), 'detailType': detail_type}
    })

    ts = datetime.now(timezone.utc).isoformat()
    sig = base64.b64encode(hmac.new(secret.encode(), f"{ts}:{payload}".encode(), hashlib.sha256).digest()).decode()

    req = urllib.request.Request(url, data=payload.encode(), headers={
        'Content-Type': 'application/json',
        'x-amzn-event-timestamp': ts,
        'x-amzn-event-signature': sig
    }, method='POST')
    with urllib.request.urlopen(req) as resp:
        print(f"Webhook response: {resp.status}")
        return {'statusCode': resp.status}
