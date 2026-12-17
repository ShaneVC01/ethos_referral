import * as TabsPrimitive from '@radix-ui/react-tabs';
import { cn } from '@/lib/utils';

export const Tabs = TabsPrimitive.Root;

/**
 * Browser style tabs: pass these as className on TabsList, TabsTrigger and TabsContent. The active tab shares its
 * colour with the panel below, so the two read as one sheet. Inactive tabs sit on a grey strip.
 */
export const BROWSER_TAB_STRIP = 'gap-0.5 border-b-0 px-0 pb-0 pt-1 shadow-[inset_0_-1px_0_var(--color-line)]';
export const BROWSER_TAB_TRIGGER =
  'mb-0 rounded-t-control border border-line border-b-line bg-panel hover:bg-line-subtle data-[state=active]:border-line data-[state=active]:border-b-surface data-[state=active]:bg-surface data-[state=active]:text-ink';
export const BROWSER_TAB_PANEL = 'rounded-b-panel border border-t-0 border-line bg-surface p-4 md:p-5';

/**
 * Horizontal tab list. Scrolls sideways on phones rather than wrapping, with no visible scrollbar.
 * Overflow-x forces overflow-y to auto, which showed a vertical scrollbar, so y is clipped explicitly.
 * The padding keeps room for the triggers' -1px bottom overlap and the focus ring, so nothing is clipped.
 */
export function TabsList({ className, ...props }: TabsPrimitive.TabsListProps) {
  return (
    <TabsPrimitive.List
      className={cn(
        'scrollbar-none flex items-center gap-1 overflow-x-auto overflow-y-hidden border-b border-line-subtle px-1 pb-px pt-1',
        className,
      )}
      {...props}
    />
  );
}

export function TabsTrigger({ className, ...props }: TabsPrimitive.TabsTriggerProps) {
  return (
    <TabsPrimitive.Trigger
      className={cn(
        'relative -mb-px inline-flex h-11 shrink-0 items-center gap-2 border-b-2 border-transparent px-3 text-base font-medium text-ink-muted',
        'hover:text-ink data-[state=active]:border-accent data-[state=active]:text-ink',
        'disabled:cursor-not-allowed disabled:text-ink-disabled md:h-9',
        className,
      )}
      {...props}
    />
  );
}

export function TabsContent({ className, ...props }: TabsPrimitive.TabsContentProps) {
  return <TabsPrimitive.Content className={cn('min-h-0 flex-1 outline-none', className)} {...props} />;
}
