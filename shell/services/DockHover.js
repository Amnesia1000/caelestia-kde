.pragma library

function hitTest(cursor, span, spacing) {
    const halfGap = (spacing || 0) / 2;
    return cursor >= -halfGap && cursor < span + halfGap;
}

function crossInside(position, areaWidth, areaHeight, isHorizontal) {
    if (!position)
        return false;
    const coord = isHorizontal ? position.y : position.x;
    const limit = isHorizontal ? areaHeight : areaWidth;
    return coord >= 0 && coord <= limit;
}

function magnification(cursor, span, itemSize, spacing, maxMagnification) {
    const maxMag = Math.max(1, maxMagnification || 1);
    if (maxMag <= 1)
        return 1;

    const dist = cursor < 0 ? -cursor : cursor > span ? cursor - span : 0;
    const reach = (itemSize + (spacing || 0)) * 2.2;
    if (reach <= 0 || dist >= reach)
        return 1;

    const factor = (1 + Math.cos((dist / reach) * Math.PI)) / 2;
    return 1 + (maxMag - 1) * factor;
}
