export function moveQuestion(questions, fromIndex, toIndex) {
  if (
    !Array.isArray(questions) ||
    !Number.isInteger(fromIndex) ||
    !Number.isInteger(toIndex) ||
    fromIndex < 0 ||
    fromIndex >= questions.length ||
    toIndex < 0 ||
    toIndex >= questions.length ||
    fromIndex === toIndex
  ) {
    return questions;
  }

  const reordered = [...questions];
  const [question] = reordered.splice(fromIndex, 1);
  reordered.splice(toIndex, 0, question);
  return reordered;
}

export function toQuestionnaireFields(builderFields, slugify) {
  const usedNames = new Set();
  return builderFields.map(({ _builderId, ...field }, index) => {
    const baseName = field.name || slugify(field.label) || `question_${index + 1}`;
    let name = baseName;
    let suffix = 2;
    while (usedNames.has(name)) name = `${baseName}_${suffix++}`;
    usedNames.add(name);
    return { ...field, name };
  });
}

export function fromQuestionnaireSchema(schema, idPrefix = 'questionnaire') {
  if (!schema || !Array.isArray(schema.fields) || !Array.isArray(schema.groups)) {
    throw new Error('Questionnaire schema must contain fields and groups arrays.');
  }
  const fields = [];
  const sections = [];
  let fieldIndex = 0;
  let sectionIndex = 0;

  const visit = (scopeFields, scopeGroups, parentId = '') => {
    const nodes = [
      ...scopeFields.map((field, index) => ({
        kind: 'field',
        value: field,
        fallbackOrder: index,
      })),
      ...scopeGroups.map((group, index) => ({
        kind: 'group',
        value: group,
        fallbackOrder: index,
      })),
    ].sort((left, right) => {
      const leftOrder = Number.isInteger(left.value?.source_order)
        ? left.value.source_order
        : left.fallbackOrder;
      const rightOrder = Number.isInteger(right.value?.source_order)
        ? right.value.source_order
        : right.fallbackOrder;
      return leftOrder - rightOrder;
    });

    nodes.forEach(({ kind, value }) => {
      if (kind === 'field') {
        const required = value.required;
        fields.push({
          ...value,
          _builderId: `${idPrefix}-question-${fieldIndex++}`,
          sectionId: parentId,
          required: required === undefined
            ? value.type !== 'note'
            : typeof required === 'string'
              ? !['no', 'false', '0'].includes(required.trim().toLowerCase())
              : Boolean(required),
          choices: Array.isArray(value.choices) ? value.choices.map(choice => ({ ...choice })) : [],
        });
        return;
      }

      const id = `${idPrefix}-section-${sectionIndex++}`;
      sections.push({
        id,
        label: value.label || '',
        type: value.type || 'group',
        parentId,
        relevant: value.relevant || '',
        required_expression: value.required_expression || '',
        ...(value.required !== undefined ? { required: value.required } : {}),
        ...(value.repeat_count !== undefined ? { repeat_count: String(value.repeat_count) } : {}),
      });
      visit(value.fields || [], value.groups || [], id);
    });
  };

  visit(schema.fields, schema.groups);
  return { fields, sections };
}

export function parseChoiceLines(value, slugify) {
  return String(value || '')
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean)
    .map((line) => {
      const separator = line.indexOf('|');
      const label = (separator < 0 ? line : line.slice(0, separator)).trim();
      const storedValue =
        separator < 0 ? '' : line.slice(separator + 1).trim();
      return { label, value: storedValue || slugify(label) };
    });
}

export function parseTranslationLines(value) {
  return String(value || '')
    .split(/\r?\n/)
    .map(line => line.trim())
    .filter(Boolean)
    .reduce((translations, line) => {
      const separator = line.indexOf('|');
      if (separator <= 0) return translations;
      const language = line.slice(0, separator).trim();
      const text = line.slice(separator + 1).trim();
      if (language && text) translations[language] = text;
      return translations;
    }, {});
}

export function parseChoiceTranslationLines(value) {
  const translations = {};
  String(value || '')
    .split(/\r?\n/)
    .map(line => line.trim())
    .filter(Boolean)
    .forEach(line => {
      const [choiceValue, language, ...text] = line.split('|');
      const translatedLabel = text.join('|').trim();
      if (!choiceValue?.trim() || !language?.trim() || !translatedLabel) return;
      translations[choiceValue.trim()] ??= {};
      translations[choiceValue.trim()][language.trim()] = translatedLabel;
    });
  return translations;
}

export function toQuestionnaireSchema(builderFields, builderSections, slugify) {
  const fields = toQuestionnaireFields(builderFields, slugify);
  const sectionIds = new Set(builderSections.map((section) => section.id));
  if (
    fields.some(
      (field) => field.sectionId && !sectionIds.has(field.sectionId),
    )
  ) {
    throw new Error('A question refers to a section that no longer exists.');
  }
  const usedNames = new Set(fields.map((field) => field.name));

  const sectionsById = new Map(builderSections.map(section => [section.id, section]));
  builderSections.forEach(section => {
    const visited = new Set();
    let parentId = section.parentId;
    while (parentId) {
      if (visited.has(parentId) || parentId === section.id) {
        throw new Error('Sections cannot contain a parent cycle.');
      }
      visited.add(parentId);
      parentId = sectionsById.get(parentId)?.parentId;
    }
  });
  const buildGroup = (section, sectionIndex) => {
      const members = fields
        .map((field, questionIndex) =>
          field.sectionId === section.id ? { field, questionIndex } : null,
        )
        .filter(Boolean);
      const children = builderSections
        .map((child, childIndex) =>
          child.parentId === section.id ? buildGroup(child, childIndex) : null,
        )
        .filter(Boolean);
      if (!members.length && !children.length) return null;
      const baseName =
        slugify(section.label) || `section_${sectionIndex + 1}`;
      let name = baseName;
      let suffix = 2;
      while (usedNames.has(name)) name = `${baseName}_${suffix++}`;
      usedNames.add(name);
      const type = section.type || 'group';
      if (type !== 'group' && type !== 'repeat') {
        throw new Error('Section type must be group or repeat.');
      }
      const repeatCountText = String(section.repeat_count ?? '').trim();
      if (
        type === 'repeat' &&
        repeatCountText &&
        (!/^\d+$/.test(repeatCountText) || Number(repeatCountText) > 100)
      ) {
        throw new Error('Fixed repeat count must be a whole number from 0 to 100.');
      }

      const group = {
        name,
        label: section.label.trim(),
        type,
        ...(section.relevant ? { relevant: section.relevant } : {}),
        ...(section.required_expression
          ? { required_expression: section.required_expression }
          : {}),
        ...(section.required !== undefined ? { required: section.required } : {}),
        ...(type === 'repeat' && repeatCountText
          ? { repeat_count: Number(repeatCountText) }
          : {}),
        fields: members.map(({ field }) => {
          const { sectionId, ...question } = field;
          return question;
        }),
        groups: children,
        source_order: members.length
          ? members[0].questionIndex
          : sectionIndex,
      };
      if (members.length && children.length) {
        group.fields = group.fields.map((field, index) => ({
          ...field,
          source_order: index,
        }));
        group.groups = group.groups.map((child, index) => ({
          ...child,
          source_order: members.length + index,
        }));
      }
      return group;
    };

  const groups = builderSections
    .filter(section => !section.parentId || !sectionsById.has(section.parentId))
    .map((section, sectionIndex) => buildGroup(section, sectionIndex))
    .filter(Boolean)
    .sort((left, right) => left.source_order - right.source_order);

  const rootFields = fields
    .map((field, index) => {
      if (field.sectionId) return null;
      const { sectionId, ...question } = field;
      return { question, index };
    })
    .filter(Boolean);
  const mixedLayout = groups.length > 0 && rootFields.length > 0;

  return {
    fields: rootFields.map(({ question, index }) =>
      mixedLayout ? { ...question, source_order: index } : question,
    ),
    groups,
  };
}
