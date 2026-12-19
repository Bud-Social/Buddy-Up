"""Inventory import: preview first, apply the reviewed batch second.

The properties under test are the ones an operator relies on: a preview never
changes stock, what was reviewed is what applies, an applied batch cannot apply
twice, and every applied row leaves an ``InventoryAdjustment`` behind.
"""

from io import BytesIO

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from rest_framework import status
from rest_framework.test import APIClient

from apps.accounts.models import User
from apps.marketplace.models import (
    InventoryAdjustment, InventoryImportBatch, Product, Shop, ShopMembership,
)
from apps.profiles.models import Profile


def make_profile(username):
    user = User.objects.create_user(email=f'{username}@example.com', password='TestPass123!')
    return Profile.objects.create(user=user, username=username, display_name=username.title())


def client_for(profile):
    client = APIClient()
    client.force_authenticate(user=profile.user)
    return client


def csv_upload(text, name='stock.csv'):
    return SimpleUploadedFile(name, text.encode('utf-8'), content_type='text/csv')


def make_pdf(lines):
    """A minimal text-layer PDF, built by hand so tests need no PDF writer."""
    content = '\n'.join(
        ['BT', '/F1 12 Tf', '16 TL', '40 740 Td']
        + [f'({line}) Tj T*' for line in lines]
        + ['ET']
    ).encode('latin-1')
    objects = [
        b'<< /Type /Catalog /Pages 2 0 R >>',
        b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        b'/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
        b'<< /Length ' + str(len(content)).encode() + b' >>\nstream\n'
        + content + b'\nendstream',
        b'<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>',
    ]
    out = bytearray(b'%PDF-1.4\n')
    offsets = []
    for index, obj in enumerate(objects, start=1):
        offsets.append(len(out))
        out += f'{index} 0 obj\n'.encode() + obj + b'\nendobj\n'
    xref = len(out)
    out += f'xref\n0 {len(objects) + 1}\n'.encode()
    out += b'0000000000 65535 f \n'
    for offset in offsets:
        out += f'{offset:010d} 00000 n \n'.encode()
    out += (f'trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\n'
            f'startxref\n{xref}\n%%EOF\n').encode()
    return bytes(out)


class InventoryImportTestBase(TestCase):
    def setUp(self):
        self.owner = make_profile('inv-owner')
        self.outsider = make_profile('inv-outsider')
        self.shop = Shop.objects.create(name='Inventory Shop', handle='inventory-shop')
        ShopMembership.objects.create(shop=self.shop, profile=self.owner, role='owner')
        self.client = client_for(self.owner)
        self.whey = Product.objects.create(
            shop=self.shop, name='Whey Isolate', barcode='123456', stock_quantity=5,
            affiliate_url='https://example.test/whey',
        )
        self.creatine = Product.objects.create(
            shop=self.shop, name='Creatine', stock_quantity=2,
            affiliate_url='https://example.test/creatine',
        )
        self.base = '/api/v1/marketplace/shops/inventory-shop/inventory/import/'

    def preview(self, text, **extra):
        return self.client.post(
            self.base, {'file': csv_upload(text), **extra}, format='multipart',
        )


class PreviewTests(InventoryImportTestBase):
    def test_preview_matches_by_barcode_and_name_without_touching_stock(self):
        res = self.preview(
            'barcode,name,quantity\n'
            '123456,,7\n'
            ',Creatine,4\n',
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        rows = res.json()['data']['rows']
        self.assertEqual([row['resulting_quantity'] for row in rows], [7, 4])
        self.whey.refresh_from_db()
        self.creatine.refresh_from_db()
        self.assertEqual(self.whey.stock_quantity, 5)
        self.assertEqual(self.creatine.stock_quantity, 2)
        self.assertEqual(InventoryAdjustment.objects.count(), 0)

    def test_unknown_and_ambiguous_rows_are_reported_not_guessed(self):
        Product.objects.create(
            shop=self.shop, name='Creatine', affiliate_url='https://example.test/c2',
        )
        res = self.preview(
            'barcode,name,quantity\n'
            '999999,,3\n'
            ',Creatine,3\n'
            ',Whey Isolate,not-a-number\n',
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        rows = res.json()['data']['rows']
        self.assertIn('No product', rows[0]['error'])
        self.assertIn('More than one', rows[1]['error'])
        self.assertIn('whole number', rows[2]['error'])
        self.assertEqual(res.json()['data']['summary']['errors'], 3)

    def test_delta_rows_preview_sequentially(self):
        res = self.preview(
            'name,quantity,mode\n'
            'Creatine,5,delta\n'
            'Creatine,-2,delta\n',
        )
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        rows = res.json()['data']['rows']
        self.assertEqual(rows[0]['previous_quantity'], 2)
        self.assertEqual(rows[0]['resulting_quantity'], 7)
        self.assertEqual(rows[1]['previous_quantity'], 7)
        self.assertEqual(rows[1]['resulting_quantity'], 5)

    def test_a_delta_that_goes_negative_is_an_error(self):
        res = self.preview('name,quantity,mode\nCreatine,-10,delta\n')
        rows = res.json()['data']['rows']
        self.assertIn('negative', rows[0]['error'])

    def test_xlsx_is_parsed(self):
        from openpyxl import Workbook

        workbook = Workbook()
        sheet = workbook.active
        sheet.append(['barcode', 'quantity'])
        sheet.append(['123456', 9])
        buffer = BytesIO()
        workbook.save(buffer)
        upload = SimpleUploadedFile(
            'stock.xlsx', buffer.getvalue(),
            content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        )
        res = self.client.post(self.base, {'file': upload}, format='multipart')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        self.assertEqual(res.json()['data']['rows'][0]['resulting_quantity'], 9)

    def test_a_text_layer_pdf_is_parsed_by_column_position(self):
        # Fixed-width columns: with Courier, character offsets are x offsets,
        # so the data words start exactly under their header.
        upload = SimpleUploadedFile(
            'stock.pdf',
            make_pdf([
                'barcode         name                quantity',
                '123456          Whey Isolate        10',
            ]),
            content_type='application/pdf',
        )
        res = self.client.post(self.base, {'file': upload}, format='multipart')
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        row = res.json()['data']['rows'][0]
        self.assertEqual(row['matched_product_name'], 'Whey Isolate')
        self.assertEqual(row['resulting_quantity'], 10)

    def test_unsupported_extension_is_refused(self):
        upload = SimpleUploadedFile('stock.txt.exe', b'nope', content_type='application/octet-stream')
        res = self.client.post(self.base, {'file': upload}, format='multipart')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(res.json()['code'], 'format_not_supported')

    def test_pdf_without_the_parser_dependency_is_a_clear_400(self):
        upload = SimpleUploadedFile('stock.pdf', b'%PDF-1.4 not really', content_type='application/pdf')
        res = self.client.post(self.base, {'file': upload}, format='multipart')
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn(res.json()['code'], ('format_not_supported', 'unreadable_pdf'))

    def test_a_non_operator_cannot_preview(self):
        res = client_for(self.outsider).post(
            self.base, {'file': csv_upload('barcode,quantity\n123456,1\n')},
            format='multipart',
        )
        self.assertEqual(res.status_code, status.HTTP_403_FORBIDDEN)

    def test_the_template_is_downloadable(self):
        res = self.client.get(f'{self.base}template/')
        self.assertEqual(res.status_code, status.HTTP_200_OK)
        self.assertIn('text/csv', res['Content-Type'])
        self.assertIn(b'barcode,name,quantity,mode', res.content)


class ApplyTests(InventoryImportTestBase):
    def _batch(self, text, **extra):
        res = self.preview(text, **extra)
        self.assertEqual(res.status_code, status.HTTP_201_CREATED, res.content)
        return res.json()['data']['id']

    def confirm(self, batch_id, **body):
        return self.client.post(
            f'{self.base}{batch_id}/', body, format='json',
        )

    def test_confirm_applies_and_audits_every_row(self):
        batch_id = self._batch('barcode,quantity\n123456,7\n')
        res = self.confirm(batch_id)
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.assertEqual(res.json()['data']['status'], 'applied')
        self.whey.refresh_from_db()
        self.assertEqual(self.whey.stock_quantity, 7)
        self.assertTrue(self.whey.stock_tracking_enabled)
        adjustment = InventoryAdjustment.objects.get()
        self.assertEqual(adjustment.previous_quantity, 5)
        self.assertEqual(adjustment.quantity, 7)
        self.assertEqual(adjustment.delta, 2)
        self.assertIn('Import', adjustment.reason)

    def test_confirm_twice_is_a_conflict(self):
        batch_id = self._batch('barcode,quantity\n123456,7\n')
        self.assertEqual(self.confirm(batch_id).status_code, status.HTTP_200_OK)
        res = self.confirm(batch_id)
        self.assertEqual(res.status_code, status.HTTP_409_CONFLICT)
        self.assertEqual(InventoryAdjustment.objects.count(), 1)

    def test_confirm_refuses_a_batch_with_errors_unless_partial(self):
        batch_id = self._batch('barcode,quantity\n123456,7\n999999,3\n')
        res = self.confirm(batch_id)
        self.assertEqual(res.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(res.json()['code'], 'rows_have_errors')
        self.whey.refresh_from_db()
        self.assertEqual(self.whey.stock_quantity, 5)

        res = self.confirm(batch_id, allow_partial=True)
        self.assertEqual(res.status_code, status.HTTP_200_OK, res.content)
        self.assertEqual(res.json()['data']['summary']['skipped'], 1)
        self.whey.refresh_from_db()
        self.assertEqual(self.whey.stock_quantity, 7)

    def test_cancel_prevents_apply(self):
        batch_id = self._batch('barcode,quantity\n123456,7\n')
        self.assertEqual(
            self.client.delete(f'{self.base}{batch_id}/').status_code,
            status.HTTP_200_OK,
        )
        self.assertEqual(self.confirm(batch_id).status_code, status.HTTP_409_CONFLICT)
        self.assertEqual(InventoryImportBatch.objects.get(id=batch_id).status, 'cancelled')

    def test_a_delta_is_rebased_on_stock_at_apply_time(self):
        batch_id = self._batch('name,quantity,mode\nCreatine,3,delta\n')
        # A sale happens between preview and confirm.
        Product.objects.filter(pk=self.creatine.pk).update(stock_quantity=10)
        self.assertEqual(self.confirm(batch_id).status_code, status.HTTP_200_OK)
        self.creatine.refresh_from_db()
        self.assertEqual(self.creatine.stock_quantity, 13,
                         'delta applies to current stock, not the previewed value')
