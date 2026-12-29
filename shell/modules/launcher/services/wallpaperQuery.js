.pragma library

function searchText(text, standalone) {
    const raw = String(text ?? "");
    if (standalone)
        return raw.trim();
    const parts = raw.split(" ");
    return parts.slice(1).join(" ");
}

function categoryForCurrent(categories, grouped, currentPath) {
    if (!currentPath || !Array.isArray(categories) || !grouped)
        return "";
    for (let i = 0; i < categories.length; i++) {
        const category = categories[i];
        const walls = grouped[category] || [];
        if (walls.some(w => w && w.path === currentPath))
            return category;
    }
    return "";
}
