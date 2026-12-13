# 舍弗勒中国市场情报看板

公开看板保留在 `index.html`，员工管理后台位于 `/admin/`。部署目标为 Vercel，数据和登录使用 Supabase。当前先搭好持续部署和审核后台骨架；原有 583 条内嵌新闻尚未迁入数据库，公开页仍显示 HTML 中的基线数据。Excel 导入按计划后续实现。

## 本地项目结构

- `index.html`：现有公开看板，保留原页面与交互。
- `admin/`：Supabase 邮箱登录、待审新闻列表、审核及手动新增表单。
- `supabase/migrations/`：数据库表、索引和 RLS 权限策略。
- `supabase/config.js`：Supabase 浏览器端 URL 与公钥配置模板。

## 接入步骤

1. 在 Supabase 创建项目。
2. 在 SQL Editor 执行 `supabase/migrations/202612130001_initial_schema.sql`。
3. 在 Supabase Authentication 的 URL Configuration 中设置站点 URL 和 `/admin/` 回调地址；配置允许登录的公司邮箱域名。
4. 把 `supabase/config.js` 中的占位值替换为 Supabase Project URL 和 anon/publishable key。该公钥可以出现在浏览器中，数据库安全依赖 RLS；绝不要放 service role key。
5. 在 `profiles` 中为获授权员工建立角色记录。首个管理员可在确认其 Auth 用户 ID 后，通过 Supabase SQL Editor 插入：

   ```sql
   insert into public.profiles (user_id, display_name, role)
   values ('替换为该员工的 Auth 用户 UUID', '管理员', 'admin');
   ```

   编辑人员使用 `editor`，只读人员使用 `viewer`。不要开放用户自行修改角色。
6. 将仓库推送到 GitHub，在 Vercel 导入该仓库并部署。每次提交到部署分支会触发新部署；`/` 是公开看板，`/admin/` 是管理后台。

## 重要说明

当前公开看板中的管理抽屉原先使用写在 HTML 里的固定访问码，并将操作、点击热度保存在浏览器本地。它不是多人后台。接入 Supabase 后应改用 `/admin/` 登录页，之后再把公开新闻读取和点击事件迁到 Supabase。原始 HTML 内嵌数据是基线，数据库迁移和历史新闻导入需要单独整理步骤，避免重复新闻。
