import { execSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { randomUUID } from 'node:crypto';

const scriptDirectory = path.dirname(fileURLToPath(import.meta.url));
const projectDirectory = path.resolve(scriptDirectory, '..');
const frontendDirectory = path.join(projectDirectory, 'frontend');
const flutterDirectory = path.join(projectDirectory, 'flutter_app');
const backendDirectory = path.join(projectDirectory, 'backend');
const outputPath = process.argv[2]
  ? path.resolve(process.argv[2])
  : path.join(projectDirectory, 'DEPENDENCY_SBOM.cdx.json');

function run(command, cwd) {
  return execSync(command, {
    cwd,
    encoding: 'utf8',
    maxBuffer: 32 * 1024 * 1024,
    windowsHide: true,
  });
}

const npmCommand =
  process.platform === 'win32'
    ? 'npm.cmd sbom --sbom-format=cyclonedx --package-lock-only'
    : 'npm sbom --sbom-format=cyclonedx --package-lock-only';
const npmBom = JSON.parse(run(npmCommand, frontendDirectory));
const npmLock = JSON.parse(
  readFileSync(path.join(frontendDirectory, 'package-lock.json'), 'utf8'),
);
const flutterDependencies = JSON.parse(
  run('flutter pub deps --json', flutterDirectory),
);
const flutterVersion = JSON.parse(
  run('flutter --version --machine', flutterDirectory),
);

const npmHashes = new Map();
for (const [lockPath, item] of Object.entries(npmLock.packages)) {
  if (!lockPath.startsWith('node_modules/') || !item.integrity) continue;
  const integrity = item.integrity
    .split(/\s+/)
    .find((value) => value.startsWith('sha512-')) ||
    item.integrity.split(/\s+/).find((value) => value.startsWith('sha256-'));
  if (!integrity) continue;
  const name =
    item.name ||
    lockPath.slice('node_modules/'.length).split('/node_modules/').pop();
  const separator = integrity.indexOf('-');
  const algorithm = integrity.slice(0, separator).toUpperCase().replace('SHA', 'SHA-');
  const content = Buffer.from(integrity.slice(separator + 1), 'base64').toString('hex');
  npmHashes.set(`${name}@${item.version}`, { alg: algorithm, content });
}

const frontendRoot = npmBom.metadata.component;
const frontendRootRef = frontendRoot['bom-ref'];
const frontendPackage = JSON.parse(
  readFileSync(path.join(frontendDirectory, 'package.json'), 'utf8'),
);
const flutterRootPackage = flutterDependencies.packages.find(
  (item) => item.kind === 'root',
);
const flutterRootRef = `pkg:generic/cmrg-flutter-enumerator@${encodeURIComponent(
  flutterRootPackage.version,
)}`;
const backendRootRef = 'pkg:generic/cmrg-fastapi-backend@1.4.0';

const components = [
  frontendRoot,
  ...npmBom.components,
  {
    'bom-ref': flutterRootRef,
    type: 'application',
    name: 'CMRG Flutter enumerator',
    version: flutterRootPackage.version,
    purl: flutterRootRef,
    properties: [
      { name: 'cmrg:source', value: 'flutter_app/pubspec.yaml' },
      { name: 'cmrg:resolution', value: 'flutter_app/pubspec.lock' },
    ],
  },
  {
    'bom-ref': backendRootRef,
    type: 'application',
    name: 'CMRG FastAPI backend',
    version: '1.4.0',
    purl: backendRootRef,
    properties: [
      { name: 'cmrg:source', value: 'backend/requirements.txt' },
      {
        name: 'cmrg:resolution',
        value: 'direct dependencies pinned; transitive dependencies are not locked',
      },
    ],
  },
];

for (const component of npmBom.components) {
  const hash = npmHashes.get(`${component.name}@${component.version}`);
  if (hash) component.hashes = [hash];
}

const flutterLockText = readFileSync(
  path.join(flutterDirectory, 'pubspec.lock'),
  'utf8',
);
const packageSection = flutterLockText.slice(
  flutterLockText.indexOf('packages:') + 'packages:'.length,
);
const flutterHashes = new Map();
for (const block of packageSection.split(
  /\r?\n(?=  [A-Za-z0-9_.+-]+:\r?\n)/,
)) {
  const name = block.match(/^  ([A-Za-z0-9_.+-]+):/m)?.[1];
  const version = block.match(/^    version: "([^"]+)"$/m)?.[1];
  const hash = block.match(/^\s{6}sha256: "([a-fA-F0-9]+)"$/m)?.[1];
  if (name && version && hash) {
    flutterHashes.set(`${name}@${version}`, hash.toLowerCase());
  }
}

const hostedFlutterPackages = flutterDependencies.packages.filter(
  (item) => item.kind !== 'root' && item.source !== 'sdk',
);
const flutterRefsByName = new Map(
  hostedFlutterPackages.map((item) => [
    item.name,
    `pkg:pub/${encodeURIComponent(item.name)}@${encodeURIComponent(
      item.version,
    )}`,
  ]),
);

for (const item of hostedFlutterPackages) {
  const ref = flutterRefsByName.get(item.name);
  const hash = flutterHashes.get(`${item.name}@${item.version}`);
  components.push({
    'bom-ref': ref,
    type: 'library',
    name: item.name,
    version: item.version,
    purl: ref,
    scope: item.kind === 'dev' ? 'optional' : 'required',
    ...(hash
      ? {
          hashes: [{ alg: 'SHA-256', content: hash }],
        }
      : {}),
    properties: [
      { name: 'cmrg:ecosystem', value: 'Dart Pub' },
      { name: 'cmrg:source', value: 'flutter_app/pubspec.lock' },
      { name: 'cmrg:resolution', value: item.kind },
      { name: 'cmrg:license-review', value: 'not included in pub dependency graph' },
    ],
    ...(item.source === 'hosted'
      ? {
          externalReferences: [
            {
              type: 'website',
              url: `https://pub.dev/packages/${encodeURIComponent(item.name)}`,
            },
          ],
        }
      : {}),
  });
}

const requirements = readFileSync(
  path.join(backendDirectory, 'requirements.txt'),
  'utf8',
);
const pythonComponents = [];
for (const rawLine of requirements.split(/\r?\n/)) {
  const line = rawLine.trim();
  if (!line || line.startsWith('#')) continue;
  const match = line.match(
    /^([A-Za-z0-9_.-]+)(?:\[([^\]]+)\])?==([A-Za-z0-9_.+-]+)(?:\s*#.*)?$/,
  );
  if (!match) {
    throw new Error(`Unpinned or unsupported requirement: ${line}`);
  }
  const [, name, extras, version] = match;
  const normalizedName = name.toLowerCase().replace(/[-_.]+/g, '-');
  const ref = `pkg:pypi/${normalizedName}@${encodeURIComponent(version)}`;
  pythonComponents.push(ref);
  components.push({
    'bom-ref': ref,
    type: 'library',
    name,
    version,
    purl: ref,
    scope: 'required',
    properties: [
      { name: 'cmrg:ecosystem', value: 'PyPI' },
      { name: 'cmrg:source', value: 'backend/requirements.txt' },
      {
        name: 'cmrg:extras',
        value: extras || 'none',
      },
      {
        name: 'cmrg:resolution',
        value: 'direct pin; transitive dependencies are not locked',
      },
      { name: 'cmrg:license-review', value: 'not included in requirements.txt' },
    ],
  });
}

const dockerFiles = [
  'backend/Dockerfile',
  'frontend/Dockerfile',
  'frontend/Dockerfile.staging',
  'docker-compose.yml',
  'docker-compose.staging.isolated.yml',
  'docker-compose.staging.mailpit.yml',
];
const dockerReferences = new Map();
for (const relativePath of dockerFiles) {
  const content = readFileSync(path.join(projectDirectory, relativePath), 'utf8');
  const expressions =
    relativePath.startsWith('docker-compose')
      ? [/^\s*image:\s*([^\s#]+)/gm]
      : [/^\s*FROM\s+([^\s#]+)/gm];
  for (const expression of expressions) {
    for (const match of content.matchAll(expression)) {
      const image = match[1];
      if (image.includes('${')) continue;
      const [imageName, digest] = image.split('@');
      const separator = imageName.lastIndexOf(':');
      const name = separator > imageName.lastIndexOf('/') ? imageName.slice(0, separator) : imageName;
      const version = separator > imageName.lastIndexOf('/') ? imageName.slice(separator + 1) : 'latest';
      const ref = `pkg:docker/${name}@${encodeURIComponent(version)}`;
      const existing = dockerReferences.get(ref);
      if (existing) {
        existing.files.add(relativePath);
      } else {
        dockerReferences.set(ref, {
          ref,
          name,
          version,
          digest,
          files: new Set([relativePath]),
        });
      }
    }
  }
}

const dockerRefs = [];
for (const image of dockerReferences.values()) {
  dockerRefs.push(image.ref);
  components.push({
    'bom-ref': image.ref,
    type: 'container',
    name: image.name,
    version: image.version,
    purl: image.ref,
    ...(image.digest
      ? {
          hashes: [
            {
              alg: 'SHA-256',
              content: image.digest.replace(/^sha256:/, ''),
            },
          ],
        }
      : {}),
    scope: image.digest ? 'optional' : 'required',
    properties: [
      {
        name: 'cmrg:source-files',
        value: [...image.files].sort().join(', '),
      },
      {
        name: 'cmrg:deployment-status',
        value: image.digest ? 'staging candidate; not pulled or run' : 'tag reference; not digest-pinned',
      },
    ],
  });
}

const dartRootDependencies = [
  ...flutterRootPackage.directDependencies,
  ...flutterRootPackage.devDependencies,
];
const flutterGraph = hostedFlutterPackages.map((item) => ({
  ref: flutterRefsByName.get(item.name),
  dependsOn: item.dependencies
    .map((dependency) => flutterRefsByName.get(dependency))
    .filter(Boolean),
}));
const flutterAppDependencies = dartRootDependencies
  .map((dependency) => flutterRefsByName.get(dependency))
  .filter(Boolean);

const appRef = `pkg:generic/cmrg-data-collect@${encodeURIComponent(
  frontendPackage.version,
)}`;
const flutterSdkRef = `pkg:generic/flutter-sdk@${encodeURIComponent(
  flutterVersion.frameworkVersion,
)}`;
const dartSdkRef = `pkg:generic/dart-sdk@${encodeURIComponent(
  flutterVersion.dartSdkVersion,
)}`;

components.push(
  {
    'bom-ref': flutterSdkRef,
    type: 'framework',
    name: 'Flutter SDK',
    version: flutterVersion.frameworkVersion,
    purl: flutterSdkRef,
  },
  {
    'bom-ref': dartSdkRef,
    type: 'framework',
    name: 'Dart SDK',
    version: flutterVersion.dartSdkVersion,
    purl: dartSdkRef,
  },
);

const uniqueRefs = new Set(components.map((component) => component['bom-ref']));
if (uniqueRefs.size !== components.length) {
  throw new Error('Duplicate component bom-ref found; SBOM was not written.');
}

const dependencies = [
  ...npmBom.dependencies,
  ...flutterGraph,
  { ref: flutterRootRef, dependsOn: flutterAppDependencies },
  { ref: backendRootRef, dependsOn: pythonComponents },
  {
    ref: appRef,
    dependsOn: [
      frontendRootRef,
      flutterRootRef,
      backendRootRef,
      flutterSdkRef,
      dartSdkRef,
      ...dockerRefs,
    ],
  },
];
const knownRefs = new Set([
  appRef,
  frontendRootRef,
  flutterRootRef,
  backendRootRef,
  flutterSdkRef,
  dartSdkRef,
  ...uniqueRefs,
]);
for (const dependency of dependencies) {
  if (!knownRefs.has(dependency.ref) ||
      dependency.dependsOn.some((ref) => !knownRefs.has(ref))) {
    throw new Error(`Unresolved SBOM dependency reference: ${dependency.ref}`);
  }
}

const bom = {
  $schema: 'http://cyclonedx.org/schema/bom-1.5.schema.json',
  bomFormat: 'CycloneDX',
  specVersion: '1.5',
  serialNumber: `urn:uuid:${randomUUID()}`,
  version: 1,
  metadata: {
    timestamp: new Date().toISOString(),
    tools: [
      ...(npmBom.metadata.tools || []),
      { vendor: 'CMRG Data Collect', name: 'generate-dependency-sbom.mjs' },
    ],
    component: {
      'bom-ref': appRef,
      type: 'application',
      name: 'CMRG Data Collect',
      version: frontendPackage.version,
      purl: appRef,
      properties: [
        {
          name: 'cmrg:scope',
          value: 'source-manifest inventory; not a release-binary SBOM',
        },
        {
          name: 'cmrg:limitations',
          value:
            'Python transitive dependencies, Dart/native plugin binaries, container layers, and complete license metadata are not resolved here.',
        },
      ],
    },
    properties: [
      {
        name: 'cmrg:source-manifests',
        value:
          'frontend/package-lock.json; flutter_app/pubspec.lock; backend/requirements.txt; Dockerfiles and Compose manifests',
      },
      {
        name: 'cmrg:security-scan',
        value: 'SBOM generation does not perform vulnerability scanning',
      },
    ],
  },
  components,
  dependencies,
};

writeFileSync(outputPath, `${JSON.stringify(bom, null, 2)}\n`, 'utf8');
console.log(
  `Wrote ${path.relative(projectDirectory, outputPath)} with ` +
    `${components.length} components (${npmBom.components.length} npm packages plus frontend root, ` +
    `${hostedFlutterPackages.length} hosted Dart, ${pythonComponents.length} direct Python, ` +
    `${dockerRefs.length} Docker references).`,
);
