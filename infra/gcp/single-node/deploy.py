#!/usr/bin/env python3
"""Upload one validated binary release, never a checkout. Run after terraform apply."""
import argparse
import hashlib
import ipaddress
import json
import re
import shlex
import shutil
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path, PurePosixPath

# ELF machine number: package folder, `architecture` terraform output.
ARCHITECTURES = {183: ('mornadb-0.1.0-gcp-linux-arm64-internal', 'arm64'),
                 62: ('mornadb-0.1.0-gcp-linux-x86_64-internal', 'x86_64')}
ROOTS = {root for root, _ in ARCHITECTURES.values()}
CA = '/opt/mornadb-gcp/ca.pem'
FILES = {'bin/morna-db', 'setup.py', 'smoke.py', 'README.md', 'LICENSE.md',
         'BUILD.json', 'VALIDATION.json', 'THIRD-PARTY-NOTICES.txt', 'SHA256SUMS.json'}


def verify_archive(path, expected):
    if not re.fullmatch(r'[0-9a-fA-F]{64}', expected):
        raise ValueError('Provide the approved release SHA-256')
    actual = hashlib.sha256(path.read_bytes()).hexdigest()
    if actual != expected.lower():
        raise ValueError('Release checksum does not match; nothing uploaded')
    with tarfile.open(path, 'r:gz') as tar:
        seen, data = set(), {}
        roots = {PurePosixPath(m.name).parts[0] for m in tar.getmembers() if PurePosixPath(m.name).parts}
        if len(roots) != 1 or not roots <= ROOTS:
            raise ValueError('Archive is not one MornaDB GCP package')
        root = roots.pop()
        for member in tar.getmembers():
            if member.name in seen:
                raise ValueError('Duplicate archive entry')
            seen.add(member.name)
            if member.isdir() and member.name in (root, root + '/bin'):
                continue
            name = str(PurePosixPath(member.name).relative_to(root))
            if not member.isfile() or name not in FILES or member.size > 256 * 1024 * 1024:
                raise ValueError('Archive contains unexpected content; source and links are forbidden')
            data[name] = tar.extractfile(member).read()
        if set(data) != FILES:
            raise ValueError('Incomplete binary release')
        manifest = json.loads(data['SHA256SUMS.json'])
        if set(manifest) != FILES - {'SHA256SUMS.json'}:
            raise ValueError('Unexpected manifest contents')
        for name, digest in manifest.items():
            if hashlib.sha256(data[name]).hexdigest() != digest:
                raise ValueError('Package manifest checksum mismatch')
        binary = data['bin/morna-db']
        machine = int.from_bytes(binary[18:20], 'little')
        if binary[:6] != b'\x7fELF\x02\x01' or ARCHITECTURES.get(machine, (None,))[0] != root:
            raise ValueError('The binary does not match the package architecture')
    return actual, ARCHITECTURES[machine]


def remote_install(digest, root, listen):
    # Only a validated hexadecimal digest enters this shell command.
    if not re.fullmatch(r'[0-9a-f]{64}', digest) or root not in ROOTS:
        raise ValueError('Invalid digest')
    # Only a validated address enters the shell command.
    listen = str(ipaddress.ip_address(listen))
    archive = 'mornadb-' + digest + '.tar.gz'
    return '\n'.join([
        'set -eu',
        'test -f /var/lib/mornadb-bootstrap/ready || { echo "Disk bootstrap not ready; inspect sudo journalctl -u google-startup-scripts.service"; exit 1; }',
        f'cd "$HOME"; printf "%s  %s\\n" {digest} {archive} | sha256sum --check --strict',
        'stage=$(mktemp -d "$HOME/mornadb-release.XXXXXX")',
        f'tar --no-same-owner --no-same-permissions -xzf {archive} -C "$stage"',
        f'cd "$stage/{root}"',
        'python3 -B smoke.py --report "$HOME/mornadb-native-validation.json"',
        # As the local benchmarks install (benchmarks/ycsb/linux.sh).
        f'sudo python3 -B setup.py --mount /mnt/disks/mornadb --listen {listen} --partitioned --pages 400000',
    ])


def gcloud_command(executable):
    # Avoid cmd.exe parsing of the remote shell script on Windows.
    path = Path(executable)
    if path.suffix.lower() == '.cmd':
        sdk = path.parent.parent
        script = sdk / 'lib/gcloud.py'
        python = sdk / 'platform/bundledpython/python.exe'
        if not script.is_file():
            raise ValueError('Cannot locate Google SDK Python entrypoint')
        return [str(python) if python.is_file() else sys.executable, str(script)]
    return [executable]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', required=True, type=Path)
    parser.add_argument('--sha256', required=True)
    parser.add_argument('--check-only', action='store_true')
    args = parser.parse_args()
    digest, (root, architecture) = verify_archive(args.archive, args.sha256)
    if args.check_only:
        print(f'Verified: binary-only {architecture} package and all manifest checksums')
        return
    terraform = shutil.which('terraform')
    gcloud = shutil.which('gcloud.cmd') or shutil.which('gcloud')
    if not terraform or not gcloud:
        raise ValueError('Install Terraform and gcloud on the deployment computer')
    cloud = gcloud_command(gcloud)
    folder = Path(__file__).resolve().parent
    target = json.loads(subprocess.check_output(
        [terraform, f'-chdir={folder}', 'output', '-json', 'deployment'], text=True))
    for key in ('project', 'zone', 'database'):
        if not re.fullmatch(r'[a-z][a-z0-9-]+', target[key]):
            raise ValueError('Unexpected deployment target')
    if target['architecture'] != architecture:
        raise ValueError(f"The database VM is {target['architecture']}; this package is {architecture}")
    flags = ['--project=' + target['project'], '--zone=' + target['zone'], '--tunnel-through-iap']
    subprocess.run([*cloud, 'compute', 'scp', *flags, str(args.archive.resolve()),
                    target['database'] + ':mornadb-' + digest + '.tar.gz'], check=True)
    # Serve on the VM's internal address (TLS with this run's CA): the
    # client VM reaches it; nothing outside the network does.
    subprocess.run([*cloud, 'compute', 'ssh', target['database'], *flags, '--command',
                    'bash -c ' + shlex.quote(remote_install(digest, root, target['database_ip'])), '--', '-t'],
                   check=True)
    client = target.get('client')
    if client:
        if not re.fullmatch(r'[a-z][a-z0-9-]+', client):
            raise ValueError('Unexpected client VM name')
        with tempfile.TemporaryDirectory() as temp:
            ca = Path(temp) / 'mornadb-ca.pem'
            subprocess.run([*cloud, 'compute', 'scp', *flags, target['database'] + ':' + CA, str(ca)], check=True)
            subprocess.run([*cloud, 'compute', 'scp', *flags, str(ca), client + ':mornadb-ca.pem'], check=True)
        print(f"Client {client}: trust ~/mornadb-ca.pem; MornaWire {target['database_ip']}:8746, "
              f"API https://{target['database_ip']}:8744")


if __name__ == '__main__':
    main()
