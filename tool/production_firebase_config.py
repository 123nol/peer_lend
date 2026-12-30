#!/usr/bin/env python3
"""Extract the Android client options from the team's Firebase configuration."""
import json
import re
import sys
from pathlib import Path


def configuration(document, package_id):
    project = document.get('project_info', {})
    project_id = project.get('project_id')
    sender = str(project.get('project_number', ''))
    if project_id != 'peerlend-project' or not re.fullmatch(r'\d+', sender):
        raise ValueError('Use the peerlend-project Android client JSON.')
    clients = [
        client for client in document.get('client', [])
        if client.get('client_info', {}).get('android_client_info', {}).get('package_name') == package_id
    ]
    if len(clients) != 1:
        raise ValueError('Exactly one Android Firebase client must match the production application ID.')
    client = clients[0]
    app_id = client.get('client_info', {}).get('mobilesdk_app_id', '')
    keys = [entry.get('current_key', '') for entry in client.get('api_key', [])]
    if not isinstance(app_id, str) or not re.fullmatch(rf'1:{sender}:android:[a-fA-F0-9]+', app_id):
        raise ValueError('The Android Firebase app ID does not match the project number.')
    if len(keys) != 1 or not isinstance(keys[0], str) or not keys[0].strip():
        raise ValueError('A single Android client API key is required.')
    return {
        'PEERLEND_FIREBASE_PROJECT_ID': project_id,
        'PEERLEND_FIREBASE_SENDER_ID': sender,
        'PEERLEND_FIREBASE_APP_ID': app_id,
        'PEERLEND_FIREBASE_API_KEY': keys[0],
        'PEERLEND_API_URL': 'https://peerlend-api.onrender.com',
    }


def main():
    if len(sys.argv) != 4:
        print('Usage: production_firebase_config.py <google-services.json> <package-id> <output.json>', file=sys.stderr)
        return 2
    try:
        document = json.loads(Path(sys.argv[1]).read_text())
        defines = configuration(document, sys.argv[2])
        output = Path(sys.argv[3])
        output.write_text(json.dumps(defines))
        output.chmod(0o600)
    except (OSError, ValueError, TypeError, AttributeError) as error:
        # Do not echo the supplied Firebase JSON or its values.
        message = str(error) if type(error) is ValueError else 'Check the Android client JSON and output path.'
        print(message, file=sys.stderr)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
