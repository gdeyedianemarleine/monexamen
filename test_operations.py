import json
import os
import time
import unittest
from contextlib import closing
from unittest.mock import patch

import accounts
import billing
import operations
import server
import test_pg_store


class Checks:
    def test_admin_report_and_versions(self):
        with closing(self.connect()) as db:
            identity=accounts.authenticate(db,dict(action="register",alias="QA_Test",secret="a-long-local-test"),"","local")
            def request(**kwargs):
                with db:
                    return operations.handle(db,kwargs)
            with patch.dict(os.environ,MISSION_ADMIN='hidden-fixture'):
                report=request(action='get')
            self.assertNotIn('hidden-fixture',json.dumps(report))
            self.assertNotIn('QA_Test',json.dumps(report))
            self.assertEqual(report['sessions'][0]['id'],identity['id'])
            self.assertEqual(request(action='revoke',id=identity['id'])['sessions'],[])
            meta=dict(operations.DEFAULT, weights={'Maths D':4})
            self.assertEqual(request(action='configure',revision=0,policy=meta)['policy'],meta)
            with self.assertRaises(accounts.AccountError):
                request(action='configure',revision=0,policy=meta)
            with self.assertRaises(accounts.AccountError):
                request(action='configure',revision=1,policy=dict(meta, weights={'Maths D': -4}))

    def test_report_with_orders_is_serializable(self):
        with closing(self.connect()) as db:
            billing._init(db)
            for n, amount in enumerate((500, 1500)):
                db.execute("""INSERT INTO billing_orders(ref,learner,site,plan,amount,created)
                    VALUES(?,?,?,?,?,?)""", (f'MB{n}', 'x', 'site', '7 jours', amount, n))
            db.commit()
            with db:
                report = operations.handle(db, {'action': 'get'})
            self.assertEqual(json.loads(json.dumps(report))['orders'],
                             [{'status': 'PENDING', 'n': 2, 'amount': 2000}])

    def test_coupon_uses_server_offer(self):
        with closing(self.connect()) as db:
            token="Bearer "+accounts.authenticate(db,dict(action="register",alias="QA_Test",secret="a-long-local-test"),"","local")['token']
            promo={'plan':'7 jours','amount':350,'expires':int(time.time())+120}
            with patch.dict(os.environ,MISSION_COUPONS=json.dumps({'ABCD':promo})):
                self.assertEqual(billing.handle(db,{'action':'coupon','code':'ABCD'},token),promo)
                with self.assertRaises(accounts.AccountError):
                    billing.handle(db,{'action':'coupon','code':'XYZ'},token)
                with patch.object(billing,'_request',side_effect=accounts.AccountError(503,"offline")) as req:
                    with self.assertRaises(accounts.AccountError):
                        billing._create(db,identity_id(db,token),'7 jours',{'url':'https://site.test/'},'ABCD')
                    self.assertEqual(req.call_args.args[2]['amount'],350)


def identity_id(db,token):
    return accounts.authenticate(db,dict(action='session'),token,'')['id']


class SQLite(Checks,unittest.TestCase):
    def connect(self):
        with patch.object(server,'DB',':memory:'):
            return server.connect()


@unittest.skipUnless(os.getenv('TEST_DATABASE_URL'),'PostgreSQL absent')
class PostgreSQL(Checks,unittest.TestCase):
    setUp=test_pg_store.PostgresTest.setUp
    connect=test_pg_store.PostgresTest.connect
