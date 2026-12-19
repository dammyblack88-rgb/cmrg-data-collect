import test from 'node:test';
import assert from 'node:assert/strict';
import {
  fromQuestionnaireSchema,
  moveQuestion,
  parseChoiceLines,
  parseChoiceTranslationLines,
  parseTranslationLines,
  toQuestionnaireFields,
  toQuestionnaireSchema,
} from '../src/questionnaireBuilder.js';

test('question ordering moves the selected item without mutating the source', () => {
  const first = { id: 'first' };
  const second = { id: 'second' };
  const third = { id: 'third' };
  const questions = [first, second, third];

  const reordered = moveQuestion(questions, 2, 0);

  assert.deepEqual(reordered, [third, first, second]);
  assert.equal(reordered[0], third);
  assert.deepEqual(questions, [first, second, third]);
});

test('question ordering leaves the list unchanged for invalid or identical indexes', () => {
  const questions = [{ id: 'first' }, { id: 'second' }];

  assert.equal(moveQuestion(questions, -1, 0), questions);
  assert.equal(moveQuestion(questions, 0, 2), questions);
  assert.equal(moveQuestion(questions, 0.5, 1), questions);
  assert.equal(moveQuestion(questions, 1, 1), questions);
});

test('ordered builder fields serialize without editor IDs and keep unique names', () => {
  const fields = [
    { _builderId: 'second', label: 'Age', type: 'number' },
    { _builderId: 'first', label: 'Age', type: 'text' },
  ];

  assert.deepEqual(
    toQuestionnaireFields(
      moveQuestion(fields, 1, 0),
      (label) => label.toLowerCase(),
    ),
    [
      { label: 'Age', type: 'text', name: 'age' },
      { label: 'Age', type: 'number', name: 'age_2' },
    ],
  );
});

test('imported questionnaire schemas hydrate into editable sections and preserve logic', () => {
  const schema = {
    schema_version: 1,
    default_language: 'en',
    fields: [],
    groups: [{
      name: 'profile',
      label: 'Respondent profile',
      type: 'group',
      fields: [
        {
          name: 'age_years',
          label: 'Age',
          type: 'number',
          required: 'yes',
          constraint: '. >= 18',
        },
        {
          name: 'health_visit',
          label: 'Visited a clinic?',
          type: 'select',
          required: 'no',
          choices: [{ label: 'Yes', value: 'yes' }],
        },
        {
          name: 'visit_reason',
          label: 'Reason for visit',
          type: 'text',
          required: false,
          relevant: "${health_visit} = 'yes'",
        },
      ],
      groups: [],
    }],
  };

  const editor = fromQuestionnaireSchema(schema, 'draft-1');
  const rebuilt = toQuestionnaireSchema(editor.fields, editor.sections, value =>
    value.toLowerCase().replaceAll(' ', '_'),
  );

  assert.equal(editor.sections[0].label, 'Respondent profile');
  assert.equal(editor.fields[0].name, 'age_years');
  assert.equal(editor.fields[0].required, true);
  assert.equal(editor.fields[1].required, false);
  assert.equal(editor.fields[2].relevant, "${health_visit} = 'yes'");
  assert.equal(rebuilt.groups[0].fields[0].name, 'age_years');
  assert.equal(rebuilt.groups[0].fields[2].relevant, "${health_visit} = 'yes'");
});

test('choice lines preserve explicit values and slugify labels without values', () => {
  assert.deepEqual(
    parseChoiceLines(
      ' Yes | consent_yes \nNo\n\nOther | other|custom ',
      (label) => label.toLowerCase().replaceAll(' ', '_'),
    ),
    [
      { label: 'Yes', value: 'consent_yes' },
      { label: 'No', value: 'no' },
      { label: 'Other', value: 'other|custom' },
    ],
  );
});

test('section assignment serializes groups with stable mixed-node source order', () => {
  const schema = toQuestionnaireSchema(
    [
      {
        _builderId: 'question-1',
        sectionId: 'section-profile',
        label: 'Age',
        type: 'number',
      },
      {
        _builderId: 'question-2',
        sectionId: '',
        label: 'Consent',
        type: 'select',
      },
      {
        _builderId: 'question-3',
        sectionId: 'section-profile',
        label: 'Gender',
        type: 'text',
      },
    ],
    [{ id: 'section-profile', label: 'Respondent profile' }],
    (label) => label.toLowerCase().replaceAll(' ', '_'),
  );

  assert.deepEqual(schema.fields, [
    {
      label: 'Consent',
      type: 'select',
      name: 'consent',
      source_order: 1,
    },
  ]);
  assert.deepEqual(schema.groups, [
    {
      name: 'respondent_profile',
      label: 'Respondent profile',
      type: 'group',
      fields: [
        { label: 'Age', type: 'number', name: 'age' },
        { label: 'Gender', type: 'text', name: 'gender' },
      ],
      groups: [],
      source_order: 0,
    },
  ]);
});

test('section serialization preserves repeat groups and bounded fixed counts', () => {
  const schema = toQuestionnaireSchema(
    [
      {
        _builderId: 'question-member',
        sectionId: 'section-household',
        label: 'Member name',
        type: 'text',
      },
    ],
    [
      {
        id: 'section-household',
        label: 'Household members',
        type: 'repeat',
        repeat_count: '2',
      },
    ],
    (label) => label.toLowerCase().replaceAll(' ', '_'),
  );

  assert.equal(schema.groups[0].type, 'repeat');
  assert.equal(schema.groups[0].repeat_count, 2);
});

test('repeat-group serialization rejects counts outside the fixed-row range', () => {
  for (const repeat_count of ['-1', '101', '2.5', '2e1']) {
    assert.throws(
      () =>
        toQuestionnaireSchema(
          [{ sectionId: 'members', label: 'Name', type: 'text' }],
          [{ id: 'members', label: 'Members', type: 'repeat', repeat_count }],
          (label) => label.toLowerCase(),
        ),
      /Fixed repeat count must be a whole number from 0 to 100/,
    );
  }
});

test('repeat-group serialization accepts both fixed-count bounds and omits blank counts', () => {
  for (const repeat_count of ['0', '100', '']) {
    const schema = toQuestionnaireSchema(
      [{ sectionId: 'members', label: 'Name', type: 'text' }],
      [{ id: 'members', label: 'Members', type: 'repeat', repeat_count }],
      (label) => label.toLowerCase(),
    );
    if (repeat_count) {
      assert.equal(schema.groups[0].repeat_count, Number(repeat_count));
    } else {
      assert.equal(Object.hasOwn(schema.groups[0], 'repeat_count'), false);
    }
  }
});

test('section serialization rejects stale question assignments', () => {
  assert.throws(
    () =>
      toQuestionnaireSchema(
        [{ sectionId: 'removed', label: 'Age', type: 'number' }],
        [],
        (label) => label.toLowerCase(),
      ),
    /section that no longer exists/,
  );
});

test('nested sections serialize as nested groups with preserved ordering', () => {
  const schema = toQuestionnaireSchema(
    [
      { sectionId: 'household', label: 'Household name', type: 'text' },
      { sectionId: 'members', label: 'Member name', type: 'text' },
    ],
    [
      { id: 'household', label: 'Household', type: 'group', parentId: '' },
      { id: 'members', label: 'Members', type: 'repeat', parentId: 'household', repeat_count: '2' },
    ],
    (label) => label.toLowerCase().replaceAll(' ', '_'),
  );

  assert.equal(schema.groups[0].name, 'household');
  assert.equal(schema.groups[0].groups[0].name, 'members');
  assert.equal(schema.groups[0].groups[0].repeat_count, 2);
  assert.equal(schema.groups[0].groups[0].fields[0].name, 'member_name');
});

test('translation lines produce language keyed metadata', () => {
  assert.deepEqual(
    parseTranslationLines(' yo | Oruko\n en | Name\ninvalid'),
    { yo: 'Oruko', en: 'Name' },
  );
});

test('translated choice lines are keyed by stored choice and language', () => {
  assert.deepEqual(
    parseChoiceTranslationLines('yes | yo | Bẹẹni\nyes | fr | Oui'),
    { yes: { yo: 'Bẹẹni', fr: 'Oui' } },
  );
});

test('nested section serialization rejects parent cycles', () => {
  assert.throws(
    () =>
      toQuestionnaireSchema(
        [{ sectionId: 'first', label: 'Age', type: 'number' }],
        [
          { id: 'first', label: 'First', parentId: 'second' },
          { id: 'second', label: 'Second', parentId: 'first' },
        ],
        (label) => label.toLowerCase(),
      ),
    /parent cycle/,
  );
});
