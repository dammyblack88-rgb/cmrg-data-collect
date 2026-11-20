import asyncio
import base64
import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.security_controls import (
    create_recovery_codes,
    create_totp_secret,
    decrypt_totp_secret,
    encrypt_totp_secret,
    recovery_code_hash,
    verify_totp,
)


class TotpSecurityControlTests(unittest.TestCase):
    def test_rfc_totp_vector_and_adjacent_window(self):
        secret = base64.b32encode(b"12345678901234567890").decode("ascii").rstrip("=")
        timestamp = datetime.fromtimestamp(59, timezone.utc)

        self.assertTrue(verify_totp(secret, "287082", timestamp))
        self.assertFalse(verify_totp(secret, "287083", timestamp))
        self.assertFalse(verify_totp(secret, "2870820", timestamp))

    def test_secret_encryption_and_random_generation(self):
        secret = create_totp_secret()
        encrypted = encrypt_totp_secret(secret)

        self.assertNotEqual(encrypted, secret)
        self.assertEqual(decrypt_totp_secret(encrypted), secret)
        with self.assertRaises(ValueError):
            decrypt_totp_secret("invalid-ciphertext")

    def test_recovery_codes_are_one_time_hashable_values(self):
        codes = create_recovery_codes()

        self.assertEqual(len(codes), 8)
        self.assertEqual(len(set(codes)), 8)
        self.assertEqual(len({recovery_code_hash(code) for code in codes}), 8)
        self.assertEqual(
            recovery_code_hash(codes[0]),
            recovery_code_hash(codes[0].replace("-", "").lower()),
        )


if __name__ == "__main__":
    unittest.main()
