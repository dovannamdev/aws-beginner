import importlib.util
import io
import os
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import patch


SOURCE_FILE = Path(__file__).resolve().parents[1] / "resize-image-lambda.py"


class FakeS3Client:
    def __init__(self):
        self.get_object_calls = []
        self.put_object_calls = []
        self.objects = {}

    def get_object(self, Bucket, Key):
        self.get_object_calls.append({"Bucket": Bucket, "Key": Key})
        return {"Body": io.BytesIO(self.objects[(Bucket, Key)])}

    def put_object(self, **kwargs):
        self.put_object_calls.append(kwargs)
        return {"ResponseMetadata": {"HTTPStatusCode": 200}}


class FakeImageObject:
    def __init__(self, image_format="JPEG", mode="RGBA", size=(1200, 800)):
        self.format = image_format
        self.mode = mode
        self.size = size

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, traceback):
        return False

    def copy(self):
        return FakeImageObject(self.format, self.mode, self.size)

    def thumbnail(self, size, resample):
        max_size = size[0]
        width, height = self.size
        ratio = min(max_size / width, max_size / height)
        self.size = (round(width * ratio), round(height * ratio))

    def convert(self, mode):
        self.mode = mode
        return self

    def save(self, output_file, **kwargs):
        output_file.write(b"resized image bytes")


class FakeImageModule(types.ModuleType):
    class Resampling:
        LANCZOS = object()

    def __init__(self):
        super().__init__("PIL.Image")
        self.open_calls = []

    def open(self, file_obj):
        self.open_calls.append(file_obj.read())
        return FakeImageObject()


def load_lambda_module(env=None):
    fake_s3_client = FakeS3Client()
    fake_boto3 = types.ModuleType("boto3")
    fake_boto3.client = lambda service_name: fake_s3_client

    fake_image = FakeImageModule()
    fake_pil = types.ModuleType("PIL")
    fake_pil.Image = fake_image

    module_name = "resize_image_lambda_under_test"
    spec = importlib.util.spec_from_file_location(module_name, SOURCE_FILE)
    module = importlib.util.module_from_spec(spec)

    with patch.dict(sys.modules, {"boto3": fake_boto3, "PIL": fake_pil, "PIL.Image": fake_image}):
        with patch.dict(os.environ, env or {}, clear=False):
            spec.loader.exec_module(module)

    module.fake_s3_client = fake_s3_client
    module.fake_image_module = fake_image
    return module


class ResizeImageLambdaTests(unittest.TestCase):
    def test_parse_image_sizes(self):
        module = load_lambda_module()

        self.assertEqual(module.parse_image_sizes("1000, 500,200, 100"), [1000, 500, 200, 100])

    def test_reads_image_sizes_from_environment(self):
        module = load_lambda_module({"IMAGE_SIZES": "64,128"})

        self.assertEqual(module.SIZES, [64, 128])

    def test_get_image_settings_supports_jpg_jpeg_png_case_insensitive(self):
        module = load_lambda_module()

        self.assertEqual(module.get_image_settings("images/photo.JPG"), ("JPEG", "image/jpeg"))
        self.assertEqual(module.get_image_settings("images/photo.jpeg"), ("JPEG", "image/jpeg"))
        self.assertEqual(module.get_image_settings("images/photo.PNG"), ("PNG", "image/png"))
        self.assertIsNone(module.get_image_settings("images/readme.txt"))

    def test_build_destination_key_removes_input_prefix(self):
        module = load_lambda_module()

        self.assertEqual(
            module.build_destination_key("images/avatar/cat.png", 500),
            "resized_500/avatar/cat.png",
        )

    def test_process_record_skips_files_outside_input_prefix(self):
        module = load_lambda_module()
        record = {"s3": {"bucket": {"name": "bucket"}, "object": {"key": "other/photo.jpg"}}}

        module.process_record(record)

        self.assertEqual(module.fake_s3_client.get_object_calls, [])
        self.assertEqual(module.fake_s3_client.put_object_calls, [])

    def test_process_record_skips_unsupported_file_type(self):
        module = load_lambda_module()
        record = {"s3": {"bucket": {"name": "bucket"}, "object": {"key": "images/readme.txt"}}}

        module.process_record(record)

        self.assertEqual(module.fake_s3_client.get_object_calls, [])
        self.assertEqual(module.fake_s3_client.put_object_calls, [])

    def test_process_record_reads_source_once_and_writes_each_size(self):
        module = load_lambda_module({"IMAGE_SIZES": "100,200"})
        module.fake_s3_client.objects[("bucket", "images/photo.jpg")] = b"source image bytes"
        record = {"s3": {"bucket": {"name": "bucket"}, "object": {"key": "images/photo.jpg"}}}

        module.process_record(record)

        self.assertEqual(
            module.fake_s3_client.get_object_calls,
            [{"Bucket": "bucket", "Key": "images/photo.jpg"}],
        )
        self.assertEqual(
            [call["Key"] for call in module.fake_s3_client.put_object_calls],
            ["resized_100/photo.jpg", "resized_200/photo.jpg"],
        )
        self.assertEqual(
            [call["ContentType"] for call in module.fake_s3_client.put_object_calls],
            ["image/jpeg", "image/jpeg"],
        )

    def test_process_record_decodes_s3_object_key(self):
        module = load_lambda_module({"IMAGE_SIZES": "100"})
        module.fake_s3_client.objects[("bucket", "images/Screenshot part_1.png")] = b"source image bytes"
        record = {
            "s3": {
                "bucket": {"name": "bucket"},
                "object": {"key": "images/Screenshot+part_1.png"},
            }
        }

        module.process_record(record)

        self.assertEqual(
            module.fake_s3_client.get_object_calls,
            [{"Bucket": "bucket", "Key": "images/Screenshot part_1.png"}],
        )
        self.assertEqual(
            module.fake_s3_client.put_object_calls[0]["Key"],
            "resized_100/Screenshot part_1.png",
        )


if __name__ == "__main__":
    unittest.main()
