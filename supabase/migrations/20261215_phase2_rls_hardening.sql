-- Phase 2 RLS Hardening Migration (Non-destructive)
-- Replaces permissive USING(true) / WITH CHECK(true) policies with strict owner/participant checks.

DROP POLICY IF EXISTS "Profiles can be updated by owner or backend" ON public.profiles;
DROP POLICY IF EXISTS "Profiles can be updated by owner only" ON public.profiles;
CREATE POLICY "Profiles can be updated by owner only" ON public.profiles
  FOR UPDATE USING (auth.uid() = id) WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Anyone can create posts" ON public.posts;
DROP POLICY IF EXISTS "Authenticated users can create own posts" ON public.posts;
CREATE POLICY "Authenticated users can create own posts" ON public.posts
  FOR INSERT WITH CHECK (auth.uid() = author_id);

DROP POLICY IF EXISTS "Anyone can create reels" ON public.reels;
DROP POLICY IF EXISTS "Views count can be incremented" ON public.reels;
DROP POLICY IF EXISTS "Authenticated users can create own reels" ON public.reels;
CREATE POLICY "Authenticated users can create own reels" ON public.reels
  FOR INSERT WITH CHECK (auth.uid() = creator_id);

DROP POLICY IF EXISTS "Users can manage follows" ON public.follows;
DROP POLICY IF EXISTS "Users can delete follows" ON public.follows;
CREATE POLICY "Users can manage own follows" ON public.follows
  FOR INSERT WITH CHECK (auth.uid() = follower_id);
CREATE POLICY "Users can delete own follows" ON public.follows
  FOR DELETE USING (auth.uid() = follower_id);

DROP POLICY IF EXISTS "Users can insert post likes" ON public.post_likes;
DROP POLICY IF EXISTS "Users can delete post likes" ON public.post_likes;
CREATE POLICY "Users can insert own post likes" ON public.post_likes
  FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can delete own post likes" ON public.post_likes
  FOR DELETE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can insert reel likes" ON public.reel_likes;
DROP POLICY IF EXISTS "Users can delete reel likes" ON public.reel_likes;
CREATE POLICY "Users can insert own reel likes" ON public.reel_likes
  FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can delete own reel likes" ON public.reel_likes
  FOR DELETE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view saved posts" ON public.saved_posts;
DROP POLICY IF EXISTS "Users can save posts" ON public.saved_posts;
DROP POLICY IF EXISTS "Users can unsave posts" ON public.saved_posts;
CREATE POLICY "Users can view own saved posts" ON public.saved_posts
  FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "Users can save own posts" ON public.saved_posts
  FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Users can unsave own posts" ON public.saved_posts
  FOR DELETE USING (auth.uid() = user_id);
