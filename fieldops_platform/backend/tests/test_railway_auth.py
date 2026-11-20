import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path


BACKEND_DIR = Path(__file__).resolve().parents[1]


class RailwayAuthTests(unittest.TestCase):
    def test_owner_signup_workspace_code_and_admin_approval_work_without_smtp(self):
        script = """
from fastapi import Response
from app.main import SessionLocal, list_forms, register, review_access_request, rotate_organization_join_code
from app.models import AccessRequest, Assignment, Form, FormVersion, Organization, Project, User
from app.schemas import AccessRequestReviewIn, RegisterIn

def signup(email, invite_code=''):
    return register(RegisterIn(
        organization_name='CMRG Research',
        organization_slug='cmrg',
        full_name=email.split('@')[0].title(),
        email=email,
        phone='+2348012345678',
        password='StrongPass123!',
        invite_code=invite_code,
    ), Response(), db)

with SessionLocal() as db:
    owner_result = signup('owner@example.test')
    owner = db.query(User).filter_by(email='owner@example.test').one()
    assert owner_result['user']['role'] == 'super_admin'
    assert owner.role == 'super_admin'

    pending_response = Response()
    pending_result = register(RegisterIn(
        organization_name='CMRG Research',
        organization_slug='cmrg',
        full_name='Pending Enumerator',
        email='pending@example.test',
        phone='+2348012345679',
        password='StrongPass123!',
    ), pending_response, db)
    access_request = db.query(AccessRequest).filter_by(
        email='pending@example.test',
    ).one()
    assert pending_response.status_code == 202
    assert pending_result['status'] == 'pending_review'
    assert access_request.email_verified is True
    approved = review_access_request(
        access_request.id,
        AccessRequestReviewIn(action='approve', assigned_role='enumerator'),
        owner,
        db,
    )
    assert approved['status'] == 'approved'
    assert db.query(User).filter_by(email='pending@example.test').one().active

    join_code = rotate_organization_join_code(owner, db)['join_code']
    joined = signup('joined@example.test', join_code)
    assert joined['user']['role'] == 'enumerator'

    organization = db.query(Organization).filter_by(slug='cmrg').one()
    project = Project(
        organization_id=organization.id,
        project_code='RAILWAY_TEST',
        name='Railway assignment test',
        created_by=owner.id,
    )
    db.add(project)
    db.flush()
    assigned_form = Form(
        organization_id=organization.id,
        title='Assigned form',
        schema={'title': 'Assigned form', 'fields': []},
        project_id=project.id,
        active=True,
    )
    unassigned_form = Form(
        organization_id=organization.id,
        title='Unassigned form',
        schema={'title': 'Unassigned form', 'fields': []},
        project_id=project.id,
        active=True,
    )
    db.add_all([assigned_form, unassigned_form])
    db.flush()
    version = FormVersion(
        form_id=assigned_form.id,
        version_number=1,
        title=assigned_form.title,
        schema=assigned_form.schema,
        created_by=owner.id,
    )
    db.add(version)
    db.flush()
    db.add(Assignment(
        organization_id=organization.id,
        project_id=project.id,
        form_id=assigned_form.id,
        form_version_id=version.id,
        enumerator_id=joined['user']['id'],
        assigned_by=owner.id,
        status='active',
    ))
    db.commit()
    visible_forms = list_forms(False, db.query(User).filter_by(
        email='joined@example.test',
    ).one(), db)
    assert [form['title'] for form in visible_forms] == ['Assigned form']
"""
        with tempfile.TemporaryDirectory(prefix="cmrg-railway-auth-") as directory:
            environment = os.environ.copy()
            environment.update({
                "DATABASE_URL": "sqlite:///" + (Path(directory) / "auth.sqlite").as_posix(),
                "DATA_DIR": str(Path(directory) / "data"),
                "ENVIRONMENT": "development",
                "PYTHONPATH": str(BACKEND_DIR),
            })
            for variable in (
                "DATABASE_HOST",
                "DATABASE_NAME",
                "DATABASE_USER",
                "DATABASE_PASSWORD",
                "BOOTSTRAP_ADMIN_TOKEN",
                "SMTP_HOST",
                "SMTP_USER",
                "SMTP_PASSWORD",
            ):
                environment.pop(variable, None)
            result = subprocess.run(
                [sys.executable, "-c", script],
                cwd=BACKEND_DIR,
                env=environment,
                capture_output=True,
                text=True,
                check=False,
            )
        self.assertEqual(result.returncode, 0, result.stderr)


if __name__ == "__main__":
    unittest.main()
