import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Color, Mesh, Texture, Vector3, type Group } from 'three';
import type { Faces } from '../src/world/geometry.ts';
import { tiles } from '../src/world/tiles.ts';

function wall(x: number, faces: Faces) {
    faces.quad(new Vector3(x, 0), new Vector3(x + 1, 0), new Vector3(x + 1, 2), new Vector3(x, 2), new Color());
}

function visible(group: Group) {
    const meshes: ReturnType<Faces['mesh']>[] = [];
    group.traverseVisible(child => {
        if (child instanceof Mesh) meshes.push(child as ReturnType<Faces['mesh']>);
    });
    return meshes;
}

const row = [{ x: 0, z: 0 }, { x: 94, z: 0 }];

void test('leaving a block releases its geometry and keeps the finish used by the next block', () => {
    const brick = new Texture();
    const street = tiles(row, 160, (site, batch) => wall(site.x, batch.surface(brick)), material => {
        material.normalScale.setScalar(0.65);
        return mesh => {
            const position = mesh.geometry.getAttribute('position');
            mesh.geometry.getAttribute('uv').setX(0, position.getX(0) / 100);
        };
    });
    const drive = (x: number) => {
        street.follow({ x, z: 0 });
        return visible(street.group).sort((a, b) =>
            a.geometry.getAttribute('position').getX(0) - b.geometry.getAttribute('position').getX(0));
    };
    const [a, b] = drive(47);
    assert.equal(a.material, b.material);
    assert.notEqual(a.geometry, b.geometry);
    assert.equal(b.material.normalScale.x, 0.65);
    assert.ok(Math.abs(b.geometry.getAttribute('uv').getX(0) - 0.94) < 1e-6);

    let released = false;
    a.geometry.addEventListener('dispose', () => { released = true; });
    a.material.addEventListener('dispose', () => assert.fail('the next block still uses this finish'));
    assert.deepEqual(drive(-150), [a]);
    const [same, rebuilt] = drive(47);
    assert.equal(same, a);
    assert.notEqual(rebuilt.geometry, b.geometry);
    assert.equal(rebuilt.material, a.material);
    assert.ok(Math.abs(rebuilt.geometry.getAttribute('uv').getX(0) - 0.94) < 1e-6);
    assert.deepEqual(drive(250), [rebuilt]);
    assert.ok(released);
});

void test('texture sharing keeps cutouts and separate tile sets independent', () => {
    const map = new Texture();
    const make = () => {
        const blocks = tiles([row[0]], 160, (site, batch) => {
            wall(site.x, batch.surface(map));
            wall(site.x + 1, batch.surface(map, true));
        });
        blocks.follow({ x: 47, z: 0 });
        return visible(blocks.group);
    };
    const [opaque, masked] = make();
    assert.equal(opaque.material.alphaTest, 0);
    assert.ok(masked.material.alphaTest > 0);
    assert.notEqual(make()[0].material, opaque.material);
});

void test('walking the village for export leaves active tiles and their fixtures alone', () => {
    const street = tiles(row, 80, (site, batch) => {
        wall(site.x, batch.surface());
        batch.fixtures.push({ position: new Vector3(site.x, 4, 0), spill: new Vector3(site.x, 0, 0), porch: false });
    }, undefined, (site, faces) => wall(site.x, faces));
    street.follow(row[0]);
    const active = visible(street.group);
    const [first] = street.fixtures;
    const blocks = Array.from(street.blocks());
    assert.equal(blocks.length, 2);
    assert.deepEqual(blocks.map(b => b.fixtures[0].position.x), [0, 94]);
    for (const block of blocks) {
        assert.ok(block.distant);
        assert.equal(visible(block.geometry).length, 1);
    }
    assert.deepEqual(visible(street.group), active);
    assert.deepEqual([...street.fixtures], [first]);
});
