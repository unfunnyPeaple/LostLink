import { useEffect, useState } from "react";
import { api } from "../../lib/api";

let cachedCategories = null;

function loadCategories() {
    if (!cachedCategories) {
        cachedCategories = api("GET", "/categories/")
            .then((list) => list.map((category) => ({ id: category.code, label: category.name })))
            .catch((error) => {
                cachedCategories = null;
                throw error;
            });
    }
    return cachedCategories;
}

export function invalidateCategories() {
    cachedCategories = null;
}

export function useCategories() {
    const [categories, setCategories] = useState([]);

    useEffect(() => {
        let active = true;

        loadCategories()
            .then((list) => {
                if (active) setCategories(list);
            })
            .catch(() => {
            });

        return () => {
            active = false;
        };
    }, []);

    const labelOf = (code) => categories.find((category) => category.id === code)?.label ?? code;

    return { categories, labelOf };
}