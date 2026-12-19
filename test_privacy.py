import unittest
import secrets
import json
from unittest.mock import patch
import os
import test_hardening
import server
from contextlib import closing


class PrivacyTests(unittest.TestCase):
    setUp = test_hardening.HardeningTests.setUp
    request = test_hardening.HardeningTests.request

    def post(self, path, body, token, expected=200):
        return self.request('/api/' + path, 'POST', json.dumps(body), expected,
                            Authorization='Bearer ' + token)

    def test_erase_with_fresh_password(self):
        pwd = secrets.token_hex(20)
        learner = self.request('/api/accounts', 'POST', json.dumps({
            'action': 'register', 'secret': pwd, 'alias': 'Test_Erase'}))
        key = learner['token']
        self.post('support', dict(action='create', subject='Cours', message='Test message'), key)
        self.post('community', dict(action='createClass', school='Mission', name='ABC'), key)
        self.post('community', dict(action='parentCode'), key)
        self.post('accounts', dict(action='erase',secret='wrong' * 4),key,403)
        self.post('accounts', dict(action='session'),key)
        self.assertTrue(self.post('accounts', dict(action='erase',secret=pwd),key)['erased'])
        self.post('accounts', dict(action='session'),key,401)
        with closing(server.connect()) as db:
            for table in ('learners','sessions','support_tickets','community_classes',
                          'community_members','community_invites','progress'):
                self.assertEqual(db.execute('SELECT count(*) FROM '+table).fetchone()[0],0,table)

    def test_separate_scopes(self):
        admin, support = secrets.token_hex(24),secrets.token_hex(24)
        with patch.dict(os.environ, MISSION_LIVE='1', MISSION_ADMIN=admin, MISSION_SUPPORT=support):
            server.validate_config()
            for path, action, good, wrong in (
                    ('community','admin',admin,support), ('support','queue',support,admin)):
                for bad in (os.environ['MISSION_AUTHOR'],os.environ['MISSION_REVIEWER'],wrong):
                    self.post(path,dict(action=action),bad,401)
                self.post(path,dict(action=action),good)
            with patch.dict(os.environ,MISSION_ADMIN=support):
                self.assertRaises(ValueError,server.validate_config)
