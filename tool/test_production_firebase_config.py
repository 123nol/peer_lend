import copy
import unittest
from production_firebase_config import configuration


class ProductionConfigTest(unittest.TestCase):
    def setUp(self):
        self.document = {
            'project_info': {'project_id': 'peerlend-project', 'project_number': '123'},
            'client': [{
                'client_info': {'mobilesdk_app_id': '1:123:android:abc123',
                                'android_client_info': {'package_name': 'com.peerlend.app'}},
                'api_key': [{'current_key': 'fictional-client-key'}],
            }],
        }

    def test_valid_config(self):
        result = configuration(self.document, 'com.peerlend.app')
        self.assertEqual(result['PEERLEND_FIREBASE_APP_ID'], '1:123:android:abc123')
        self.assertEqual(result['PEERLEND_API_URL'], 'https://peerlend-api.onrender.com')

    def test_package_mismatch(self):
        with self.assertRaises(ValueError):
            configuration(self.document, 'com.example.peer_lend')

    def test_project_mismatch(self):
        self.document['project_info']['project_id'] = 'demo-peer-lend'
        with self.assertRaises(ValueError):
            configuration(self.document, 'com.peerlend.app')

    def test_duplicate_clients(self):
        self.document['client'].append(copy.deepcopy(self.document['client'][0]))
        with self.assertRaises(ValueError):
            configuration(self.document, 'com.peerlend.app')

    def test_wrong_app_type(self):
        self.document['client'][0]['client_info']['mobilesdk_app_id'] = '1:123:web:abc123'
        with self.assertRaises(ValueError):
            configuration(self.document, 'com.peerlend.app')


if __name__ == '__main__':
    unittest.main()
