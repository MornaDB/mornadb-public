import hashlib
import io
import json
import tarfile
import tempfile
import unittest
from pathlib import Path

import deploy


class PackageBoundaryTests(unittest.TestCase):
    def package(self, folder, extra=None, tamper=False, architecture=183, root=None):
        binary = bytearray(20)
        binary[:6] = b'\x7fELF\x02\x01'
        binary[18:20] = architecture.to_bytes(2, 'little')
        data = {name: b'fixture' for name in deploy.FILES - {'SHA256SUMS.json'}}
        data['bin/morna-db'] = bytes(binary)
        manifest = {name: hashlib.sha256(value).hexdigest() for name, value in data.items()}
        data['SHA256SUMS.json'] = json.dumps(manifest).encode()
        if tamper:
            data['setup.py'] = b'changed after manifest'
        if extra:
            data[extra] = b'not allowed'
        path = Path(folder) / 'test.tar.gz'
        with tarfile.open(path, 'w:gz') as tar:
            for name, value in data.items():
                info = tarfile.TarInfo((root or deploy.ARCHITECTURES[183][0]) + '/' + name)
                info.size = len(value)
                tar.addfile(info, io.BytesIO(value))
        return path, hashlib.sha256(path.read_bytes()).hexdigest()

    def test_valid_binary_package(self):
        with tempfile.TemporaryDirectory() as folder:
            path, digest = self.package(folder)
            self.assertEqual(deploy.verify_archive(path, digest), (digest, deploy.ARCHITECTURES[183]))
        with tempfile.TemporaryDirectory() as folder:
            path, digest = self.package(folder, architecture=62, root=deploy.ARCHITECTURES[62][0])
            self.assertEqual(deploy.verify_archive(path, digest)[1][1], 'x86_64')

    def test_reject_source_and_traversal(self):
        for extra in ('src/main.rs', '../outside', '/absolute'):
            with self.subTest(extra=extra), tempfile.TemporaryDirectory() as folder:
                path, digest = self.package(folder, extra=extra)
                with self.assertRaises(ValueError):
                    deploy.verify_archive(path, digest)

    def test_reject_modified_package_and_wrong_architecture(self):
        # An x86-64 binary in the ARM64 folder, an unknown machine.
        for options in ({'tamper': True}, {'architecture': 62}, {'architecture': 40}):
            with self.subTest(options=options), tempfile.TemporaryDirectory() as folder:
                path, digest = self.package(folder, **options)
                with self.assertRaises(ValueError):
                    deploy.verify_archive(path, digest)

    def test_reject_untrusted_release_hash(self):
        with tempfile.TemporaryDirectory() as folder:
            path, _ = self.package(folder)
            with self.assertRaises(ValueError):
                deploy.verify_archive(path, '0' * 64)
        root = deploy.ARCHITECTURES[62][0]
        with self.assertRaises(ValueError):
            deploy.remote_install('$(unexpected-command)', root, '10.0.0.2')
        with self.assertRaises(ValueError):
            deploy.remote_install('a' * 64, root, '10.0.0.2; reboot')
        with self.assertRaises(ValueError):
            deploy.remote_install('a' * 64, '../elsewhere', '10.0.0.2')
        self.assertIn('--listen 10.0.0.2', deploy.remote_install('a' * 64, root, '10.0.0.2'))


if __name__ == '__main__':
    unittest.main()
