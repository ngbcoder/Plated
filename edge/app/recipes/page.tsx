'use client';

import { useEffect, useState } from 'react';
import Link from 'next/link';
import { fetchSyncData, type Recipe } from '@/lib/sync';

export default function RecipeBoxPage() {
  const [recipes, setRecipes] = useState<Recipe[]>([]);
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    async function loadRecipes() {
      try {
        const data = await fetchSyncData();
        if (data && Array.isArray(data.recipes)) {
          const active = data.recipes.filter((r: Recipe) => !r.deletedAt);
          setRecipes(active);
        }
      } catch (err) {
        setError(
          err instanceof Error ? err.message : 'Failed to fetch recipes',
        );
      } finally {
        setLoading(false);
      }
    }
    loadRecipes();
  }, []);

  const filtered = recipes.filter(
    (r) =>
      r.title.toLowerCase().includes(search.toLowerCase()) ||
      (r.notes && r.notes.toLowerCase().includes(search.toLowerCase())),
  );

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-3xl font-serif font-bold text-[#1E1B18]">
            Recipe Box
          </h1>
          <p className="text-sm text-[#78716C]">
            Your synced family recipe collection
          </p>
        </div>

        <Link
          href="/recipes/new"
          className="inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-full bg-[#C85A32] text-white font-medium hover:bg-[#b04d27] transition-colors shadow-sm self-start sm:self-auto"
        >
          + Add Recipe
        </Link>
      </div>

      <div className="relative">
        <input
          type="text"
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          placeholder="Search recipes or ingredients..."
          className="w-full px-5 py-3 rounded-2xl bg-white border border-[#E8E2D9] focus:outline-none focus:ring-2 focus:ring-[#C85A32] text-sm shadow-sm"
        />
      </div>

      {loading && (
        <div className="text-center py-12 text-[#78716C] animate-pulse">
          Loading recipes from cloud sync...
        </div>
      )}

      {error && (
        <div className="p-4 rounded-2xl bg-amber-50 text-amber-800 border border-amber-200 text-sm">
          {error}{' '}
          <Link href="/login" className="underline font-semibold">
            Sign in
          </Link>
        </div>
      )}

      {!loading && filtered.length === 0 && (
        <div className="text-center py-16 bg-white rounded-3xl border border-[#E8E2D9] p-8">
          <h3 className="text-lg font-serif font-bold text-[#1E1B18] mb-1">
            No recipes found
          </h3>
          <p className="text-sm text-[#78716C] mb-4">
            {search ? 'Try adjusting your search' : 'Add your first recipe to get started'}
          </p>
          <Link
            href="/recipes/new"
            className="inline-flex items-center gap-2 px-4 py-2 rounded-full bg-[#C85A32] text-white text-sm font-medium"
          >
            Create Recipe
          </Link>
        </div>
      )}

      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
        {filtered.map((recipe) => {
          let ingredientsCount = 0;
          try {
            const parsed = JSON.parse(recipe.ingredientsJson);
            if (Array.isArray(parsed)) ingredientsCount = parsed.length;
          } catch (_) {}

          return (
            <Link
              key={recipe.id}
              href={`/recipes/${recipe.id}`}
              className="group bg-white rounded-3xl border border-[#E8E2D9] p-6 hover:shadow-md transition-all flex flex-col justify-between"
            >
              <div>
                <div className="flex items-start justify-between gap-2 mb-3">
                  <h2 className="font-serif font-bold text-lg group-hover:text-[#C85A32] transition-colors line-clamp-1">
                    {recipe.title}
                  </h2>
                  {recipe.isFavorite && (
                    <span className="text-red-500 font-bold text-sm">♥</span>
                  )}
                </div>

                <p className="text-xs text-[#78716C] line-clamp-2 mb-4">
                  {recipe.notes || 'No description notes provided.'}
                </p>
              </div>

              <div className="flex items-center justify-between text-xs text-[#78716C] pt-4 border-t border-[#F2EDE4]">
                <span>⏱ {recipe.prepTimeMinutes + recipe.cookTimeMinutes} mins</span>
                <span>🍽 {recipe.servings} servings</span>
                <span>📝 {ingredientsCount} items</span>
              </div>
            </Link>
          );
        })}
      </div>
    </div>
  );
}
