'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import RecipeForm from '@/components/RecipeForm';
import {
  pushSyncMutation,
  recipeFromFormValues,
  recipeMutation,
  type RecipeFormValues,
} from '@/lib/sync';

export default function NewRecipePage() {
  const router = useRouter();

  async function handleSubmit(values: RecipeFormValues) {
    const now = Date.now();
    const recipe = recipeFromFormValues(
      crypto.randomUUID(),
      values,
      now,
    );
    await pushSyncMutation(recipeMutation(recipe, now));
    router.push('/recipes');
    router.refresh();
  }

  return (
    <div className="max-w-2xl mx-auto py-4 space-y-6">
      <Link
        href="/recipes"
        className="inline-flex items-center gap-2 text-sm font-medium text-[#78716C] hover:text-[#C85A32] transition-colors"
      >
        ← Back to Recipe Box
      </Link>

      <RecipeForm
        heading="Add New Recipe"
        submitLabel="Save & Sync Recipe"
        savingLabel="Saving Recipe..."
        onSubmit={handleSubmit}
      />
    </div>
  );
}
