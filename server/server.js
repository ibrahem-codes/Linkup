const express = require("express");
const cors = require("cors");
const crypto = require("crypto");
// Always prefer values from server/.env even if env vars already exist.
require("dotenv").config({ override: true });

const app = express();
app.use(cors());
app.use(express.json({ limit: "1mb" }));

function getBearerToken(req) {
  const h = req.headers?.authorization || req.headers?.Authorization;
  if (!h || typeof h !== "string") return null;
  const m = h.match(/^Bearer\s+(.+)$/i);
  return m ? m[1] : null;
}

// -----------------------------
// Admin auth (server-side only)
// -----------------------------
function getServiceRoleKey() {
  const k = process.env.SUPABASE_SERVICE_ROLE_KEY;
  if (!k) {
    throw new Error(
      "Missing SUPABASE_SERVICE_ROLE_KEY in server/.env (required for admin endpoints)."
    );
  }
  return k;
}

function getAdminPassword() {
  const p = process.env.ADMIN_PASSWORD;
  if (!p) {
    throw new Error("Missing ADMIN_PASSWORD in server/.env.");
  }
  return p;
}

function getAdminTokenSecret() {
  const s = process.env.ADMIN_TOKEN_SECRET;
  if (!s) {
    throw new Error("Missing ADMIN_TOKEN_SECRET in server/.env.");
  }
  return s;
}

function signAdminToken({ expMs }) {
  const exp = Date.now() + (typeof expMs === "number" ? expMs : 12 * 60 * 60 * 1000);
  const payload = { exp };
  const payloadB64 = Buffer.from(JSON.stringify(payload), "utf8").toString("base64url");
  const sig = crypto
    .createHmac("sha256", getAdminTokenSecret())
    .update(payloadB64)
    .digest("base64url");
  return `${payloadB64}.${sig}`;
}

function verifyAdminToken(token) {
  if (!token || typeof token !== "string") return false;
  const parts = token.split(".");
  if (parts.length !== 2) return false;
  const [payloadB64, sig] = parts;
  const expected = crypto
    .createHmac("sha256", getAdminTokenSecret())
    .update(payloadB64)
    .digest("base64url");
  if (sig !== expected) return false;
  try {
    const payload = JSON.parse(Buffer.from(payloadB64, "base64url").toString("utf8"));
    if (!payload || typeof payload.exp !== "number") return false;
    return Date.now() < payload.exp;
  } catch {
    return false;
  }
}

function requireAdmin(req) {
  const token = getBearerToken(req);
  if (!verifyAdminToken(token)) {
    const err = new Error("admin_unauthorized");
    err.statusCode = 401;
    throw err;
  }
}

function tryParseAction(text) {
  if (!text || typeof text !== "string") return null;
  const t = text.trim();
  if (!(t.startsWith("{") && t.endsWith("}"))) return null;
  try {
    const obj = JSON.parse(t);
    if (!obj || typeof obj !== "object") return null;
    if (obj.action === "update_bio" && typeof obj.bio === "string") {
      return {
        action: "update_bio",
        bio: obj.bio,
        reply: typeof obj.reply === "string" ? obj.reply : null,
      };
    }
    if (obj.action === "create_post" && typeof obj.content === "string") {
      return {
        action: "create_post",
        content: obj.content,
        image_path: typeof obj.image_path === "string" ? obj.image_path : null,
        reply: typeof obj.reply === "string" ? obj.reply : null,
      };
    }
    if (obj.action === "create_comment" && typeof obj.content === "string") {
      return {
        action: "create_comment",
        post_id: typeof obj.post_id === "string" ? obj.post_id : null,
        content: obj.content,
        parent_comment_id:
          typeof obj.parent_comment_id === "string" ? obj.parent_comment_id : null,
        reply: typeof obj.reply === "string" ? obj.reply : null,
      };
    }
    return null;
  } catch {
    return null;
  }
}

function normalizeCvData(cvData) {
  if (cvData == null) return {};
  if (typeof cvData === "object" && !Array.isArray(cvData)) return cvData;
  if (typeof cvData === "string") {
    try {
      const parsed = JSON.parse(cvData);
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
        return parsed;
      }
    } catch {
      // ignore
    }
  }
  return {};
}

async function supabaseFetch(path, { method = "GET", token, body } = {}) {
  const supabaseUrl = process.env.SUPABASE_URL;
  const anonKey = process.env.SUPABASE_ANON_KEY;
  if (!supabaseUrl || !anonKey) {
    throw new Error(
      "Supabase config missing. Set SUPABASE_URL and SUPABASE_ANON_KEY in server/.env."
    );
  }
  const url = `${supabaseUrl}${path}`;
  const headers = {
    apikey: anonKey,
    Authorization: `Bearer ${token}`,
    "Content-Type": "application/json",
  };
  const r = await fetch(url, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await r.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { ok: r.ok, status: r.status, text, json };
}

async function supabaseRest({ token, method, table, query = "", body, prefer }) {
  const supabaseUrl = process.env.SUPABASE_URL;
  const anonKey = process.env.SUPABASE_ANON_KEY;
  if (!supabaseUrl || !anonKey) {
    throw new Error(
      "Supabase config missing. Set SUPABASE_URL and SUPABASE_ANON_KEY in server/.env."
    );
  }
  const url = `${supabaseUrl}/rest/v1/${table}${query}`;
  const headers = {
    apikey: anonKey,
    Authorization: `Bearer ${token}`,
    "Content-Type": "application/json",
  };
  if (prefer) headers.Prefer = prefer;
  const r = await fetch(url, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await r.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { ok: r.ok, status: r.status, text, json };
}

async function supabaseAdminRest({ method, table, query = "", body, prefer }) {
  const supabaseUrl = process.env.SUPABASE_URL;
  const serviceKey = getServiceRoleKey();
  if (!supabaseUrl) {
    throw new Error("Supabase config missing. Set SUPABASE_URL in server/.env.");
  }
  const url = `${supabaseUrl}/rest/v1/${table}${query}`;
  const headers = {
    apikey: serviceKey,
    Authorization: `Bearer ${serviceKey}`,
    "Content-Type": "application/json",
  };
  if (prefer) headers.Prefer = prefer;
  const r = await fetch(url, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await r.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { ok: r.ok, status: r.status, text, json };
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function generateId() {
  // Use a collision-resistant id to avoid Date.now() duplicates on some systems.
  // Keep it as text to match existing schema (no UUID type required).
  return `${Date.now()}_${crypto.randomBytes(6).toString("hex")}`;
}

async function getMyProfile(token) {
  // 1) Get user id from JWT
  const userRes = await supabaseFetch("/auth/v1/user", { token });
  if (!userRes.ok) {
    throw new Error(
      `Supabase auth error (${userRes.status}): ${userRes.text || "unknown"}`
    );
  }
  const userId = userRes.json?.id;
  if (!userId) throw new Error("Supabase auth returned no user id.");

  // 2) Try to read username/user_type from public.users (preferred)
  const profileRes = await supabaseRest({
    token,
    method: "GET",
    table: "users",
    query: `?select=username,user_type&id=eq.${encodeURIComponent(userId)}`,
  });
  let username = null;
  let userType = null;
  if (profileRes.ok && Array.isArray(profileRes.json) && profileRes.json[0]) {
    username = profileRes.json[0].username ?? null;
    userType = profileRes.json[0].user_type ?? null;
  }

  // 3) Fallback to auth metadata if table select is restricted
  if (!username) username = userRes.json?.user_metadata?.username ?? null;
  if (!userType) userType = userRes.json?.user_metadata?.user_type ?? null;

  if (!username || !userType) {
    throw new Error(
      "Missing username/user_type for current user. Ensure public.users has username + user_type, or store them in auth user_metadata."
    );
  }

  return { userId, username, userType };
}

async function createPost({ token, content, image_path }) {
  const { username, userType } = await getMyProfile(token);
  const trimmed = content.trim();
  if (!trimmed) throw new Error("content is required");
  if (trimmed.length > 2000) throw new Error("content is too long (max 2000)");

  // Generate a collision-resistant id. Retry on rare collisions.
  for (let i = 0; i < 5; i++) {
    const id = generateId();
    const body = {
      id,
      author_username: username,
      author_type: userType,
      content: trimmed,
    };
    if (image_path && typeof image_path === "string") body.image_path = image_path;

    const ins = await supabaseRest({
      token,
      method: "POST",
      table: "posts",
      body,
      prefer: "return=representation",
    });
    if (ins.ok) return { id };

    // Unique violation
    if (ins.status === 409 || (ins.text || "").includes("duplicate")) {
      await sleep(1);
      continue;
    }
    throw new Error(`Supabase insert post error (${ins.status}): ${ins.text}`);
  }
  throw new Error("Failed to generate unique post id, please retry.");
}

async function createComment({ token, post_id, content, parent_comment_id }) {
  const { username, userType } = await getMyProfile(token);
  const pid = post_id.trim();
  const trimmed = content.trim();
  if (!pid) throw new Error("post_id is required");
  if (!trimmed) throw new Error("content is required");
  if (trimmed.length > 1500) throw new Error("content is too long (max 1500)");

  for (let i = 0; i < 5; i++) {
    const id = generateId();
    const body = {
      id,
      post_id: pid,
      author_username: username,
      author_type: userType,
      content: trimmed,
    };
    if (parent_comment_id && typeof parent_comment_id === "string") {
      body.parent_comment_id = parent_comment_id;
    }

    const ins = await supabaseRest({
      token,
      method: "POST",
      table: "post_comments",
      body,
      prefer: "return=representation",
    });
    if (ins.ok) return { id };
    if (ins.status === 409 || (ins.text || "").includes("duplicate")) {
      await sleep(1);
      continue;
    }
    throw new Error(`Supabase insert comment error (${ins.status}): ${ins.text}`);
  }
  throw new Error("Failed to generate unique comment id, please retry.");
}

async function updateMyBio({ token, bio, userType }) {
  // Get current user id from JWT
  const userRes = await supabaseFetch("/auth/v1/user", { token });
  if (!userRes.ok) {
    throw new Error(
      `Supabase auth error (${userRes.status}): ${userRes.text || "unknown"}`
    );
  }
  const userId = userRes.json?.id;
  if (!userId) throw new Error("Supabase auth returned no user id.");

  // Load existing cv_data so we don't overwrite other fields.
  const getRes = await supabaseFetch(
    `/rest/v1/users?select=cv_data&id=eq.${encodeURIComponent(userId)}`,
    { token }
  );
  if (!getRes.ok) {
    throw new Error(
      `Supabase read error (${getRes.status}): ${getRes.text || "unknown"}`
    );
  }
  const currentCvData = Array.isArray(getRes.json)
    ? getRes.json?.[0]?.cv_data
    : null;
  const cvDataObj = normalizeCvData(currentCvData);
  cvDataObj.bio = bio;

  const supabaseUrl = process.env.SUPABASE_URL;
  const anonKey = process.env.SUPABASE_ANON_KEY;
  const patchUrl = `${supabaseUrl}/rest/v1/users?id=eq.${encodeURIComponent(
    userId
  )}`;
  const patchRes = await fetch(patchUrl, {
    method: "PATCH",
    headers: {
      apikey: anonKey,
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
      Prefer: "return=minimal",
    },
    body: JSON.stringify({
      cv_data: cvDataObj,
      ...(userType === "company" ? { company_description: bio } : null),
    }),
  });
  const patchText = await patchRes.text();
  if (!patchRes.ok) {
    throw new Error(
      `Supabase update error (${patchRes.status}): ${patchText || "unknown"}`
    );
  }
}

app.get("/health", (req, res) => {
  res.json({ ok: true });
});

// ✅ Endpoint للتحقق من تحديث السيرفر
app.get("/admin/version", (req, res) => {
  res.json({ 
    version: "2.0.0",
    features: [
      "check_existing_users_before_create",
      "create_auth_user_first",
      "detailed_logging"
    ],
    timestamp: new Date().toISOString()
  });
});

// -----------------------------
// Admin API
// -----------------------------
app.post("/admin/login", (req, res) => {
  try {
    const { password } = req.body ?? {};
    if (!password || typeof password !== "string") {
      return res.status(400).json({ error: "password is required" });
    }
    if (password !== getAdminPassword()) {
      return res.status(401).json({ error: "invalid password" });
    }
    const token = signAdminToken({ expMs: 12 * 60 * 60 * 1000 });
    return res.json({ token });
  } catch (e) {
    return res.status(500).json({ error: "Server error", details: String(e) });
  }
});

app.get("/admin/users", async (req, res) => {
  try {
    requireAdmin(req);
    const r = await supabaseAdminRest({
      method: "GET",
      table: "users",
      query: "?select=*",
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    return res.json({ users: r.json ?? [] });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.post("/admin/users", async (req, res) => {
  try {
    requireAdmin(req);
    const { user } = req.body ?? {};
    if (!user || typeof user !== "object") {
      return res.status(400).json({ error: "user is required" });
    }

    // Accept camelCase from Flutter's UserModel.toJson()
    const email = user.email ? String(user.email).trim() : null;
    const username = user.username ? String(user.username).trim() : null;
    const userType = user.userType ? String(user.userType) : null;
    const cvData = user.cvData ?? null;

    if (!userType) return res.status(400).json({ error: "userType is required" });
    if (!cvData || typeof cvData !== "object") {
      return res.status(400).json({ error: "cvData is required" });
    }

    // ✅ التحقق من وجود email أو username قبل الإنشاء
    let existingUser = null;
    
    // التحقق من email
    if (email && email.length > 0) {
      const checkEmailRes = await supabaseAdminRest({
        method: "GET",
        table: "users",
        query: `?email=eq.${encodeURIComponent(email)}&select=id,username,email`,
      });
      if (checkEmailRes.ok && Array.isArray(checkEmailRes.json) && checkEmailRes.json.length > 0) {
        existingUser = checkEmailRes.json[0];
        console.log(`⚠️ Email ${email} already exists in users table with ID: ${existingUser.id}`);
      }
    }

    // إذا لم يكن موجود بالemail، تحقق من username
    if (!existingUser && username && username.length > 0) {
      const checkUsernameRes = await supabaseAdminRest({
        method: "GET",
        table: "users",
        query: `?username=eq.${encodeURIComponent(username)}&select=id,username,email`,
      });
      if (checkUsernameRes.ok && Array.isArray(checkUsernameRes.json) && checkUsernameRes.json.length > 0) {
        existingUser = checkUsernameRes.json[0];
        console.log(`⚠️ Username ${username} already exists in users table with ID: ${existingUser.id}`);
      }
    }

    // إذا كان المستخدم موجوداً، إرجاع خطأ واضح
    if (existingUser) {
      const conflictField = existingUser.email === email ? 'email' : 'username';
      const conflictValue = existingUser.email === email ? email : username;
      return res.status(409).json({ 
        error: "user_already_exists",
        message: `User with ${conflictField} "${conflictValue}" already exists`,
        details: `The ${conflictField} is already registered. Use a different ${conflictField} or update the existing user.`,
        existing_user_id: existingUser.id
      });
    }

    let id;
    
    // إذا كان هناك email، أنشئ مستخدم في Auth أولاً
    if (email && email.length > 0) {
      try {
        // إنشاء مستخدم في Supabase Auth باستخدام Management API
        const serviceKey = getServiceRoleKey();
        const supabaseUrl = process.env.SUPABASE_URL;
        const authUrl = `${supabaseUrl}/auth/v1/admin/users`;
        
        // كلمة مرور عشوائية مؤقتة
        const tempPassword = `temp_${crypto.randomBytes(8).toString("hex")}`;
        
        console.log(`📧 Creating Auth user for email: ${email}`);
        
        const authResponse = await fetch(authUrl, {
          method: "POST",
          headers: {
            "apikey": serviceKey,
            "Authorization": `Bearer ${serviceKey}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            email: email,
            password: tempPassword,
            email_confirm: true, // تأكيد البريد تلقائياً
            user_metadata: {
              username: username || null,
              user_type: userType,
            },
          }),
        });

        const authResponseText = await authResponse.text();
        console.log(`📡 Auth API response status: ${authResponse.status}`);
        console.log(`📡 Auth API response body: ${authResponseText}`);

        if (!authResponse.ok) {
          // البريد مسجل في Auth: لا نستخدم UUID عشوائي (يخالف users_id_fkey → auth.users)
          if (authResponse.status === 422 || authResponse.status === 409) {
            console.log(`⚠️ Email already exists in Auth: ${email}`);
            return res.status(409).json({
              error: "auth_email_already_exists",
              message: "This email is already registered in the authentication system. Use a different email.",
              details: authResponseText,
            });
          }
          return res.status(authResponse.status).json({
            error: "auth error",
            details: authResponseText,
          });
        } else {
          let authData;
          try {
            authData = JSON.parse(authResponseText);
          } catch {
            authData = null;
          }
          // دعم أشكال الاستجابة: { id }, { user: { id } }, { data: { user: { id } } }
          id = authData?.id || authData?.user?.id || authData?.data?.user?.id || authData?.data?.id;
          if (!id || typeof id !== 'string') {
            console.error(`❌ Auth: no ID in response. Raw (300): ${String(authResponseText).slice(0, 300)}`);
            return res.status(500).json({ error: "Auth user created but no ID returned", details: authResponseText });
          }
          console.log(`✅ Auth user created with ID: ${id} (waiting 500ms before insert)`);
          // انتظار قصير لضمان ظهور المستخدم في auth.users قبل INSERT في public.users
          await new Promise((r) => setTimeout(r, 500));
        }
      } catch (authErr) {
        console.error(`❌ Error creating Auth user: ${authErr}`);
        return res.status(500).json({
          error: "auth_create_failed",
          message: "Failed to create authentication account. Please try again.",
          details: String(authErr),
        });
      }
    } else {
      return res.status(400).json({
        error: "email_required",
        message: "Email is required to create an employee. public.users.id must reference auth.users.",
      });
    }

    console.log(`📝 Final user ID to insert (from Auth): ${id}`);

    const body = {
      id,
      email: email || null,
      username: username || null,
      password: "",
      user_type: userType,
      cv_data: JSON.stringify(cvData),
      views_count: Number(user.viewsCount || 0),
      viewed_by: Array.isArray(user.viewedBy) ? user.viewedBy : [],
      favorited_by: Array.isArray(user.favoritedBy) ? user.favoritedBy : [],
      favorite_cvs: Array.isArray(user.favoriteCVs) ? user.favoriteCVs : [],
      has_paid: Boolean(user.hasPaid || false),
      profile_image_url: user.profileImageUrl ? String(user.profileImageUrl) : null,
      company_image_url: user.companyImageUrl ? String(user.companyImageUrl) : null,
      company_description: user.companyDescription ? String(user.companyDescription) : null,
      is_admin_created: Boolean(user.isAdminCreated || false),
      created_at: new Date().toISOString(),
      updated_at: new Date().toISOString(),
    };

    // UPSERT: إذا trigger يدرج في public.users عند إنشاء Auth، نحدّث الصف بدل 23505
    const r = await supabaseAdminRest({
      method: "POST",
      table: "users",
      body,
      prefer: "return=representation, resolution=merge-duplicates",
    });
    if (!r.ok) {
      return res.status(r.status).json({ error: "supabase error", details: r.text });
    }
    return res.json({ ok: true, id });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.get("/admin/users/:username", async (req, res) => {
  try {
    requireAdmin(req);
    const username = req.params.username;
    if (!username) return res.status(400).json({ error: "username is required" });
    const r = await supabaseAdminRest({
      method: "GET",
      table: "users",
      query: `?select=*&username=eq.${encodeURIComponent(username)}`,
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    const row = Array.isArray(r.json) ? r.json[0] : null;
    return res.json({ user: row ?? null });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.patch("/admin/users/:username", async (req, res) => {
  try {
    requireAdmin(req);
    const username = req.params.username;
    const { data } = req.body ?? {};
    if (!username) return res.status(400).json({ error: "username is required" });
    if (!data || typeof data !== "object") return res.status(400).json({ error: "data is required" });
    const r = await supabaseAdminRest({
      method: "PATCH",
      table: "users",
      query: `?username=eq.${encodeURIComponent(username)}`,
      body: { ...data, updated_at: new Date().toISOString() },
      prefer: "return=representation",
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    return res.json({ ok: true });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.delete("/admin/users/:username", async (req, res) => {
  try {
    requireAdmin(req);
    const username = req.params.username;
    if (!username) return res.status(400).json({ error: "username is required" });
    const r = await supabaseAdminRest({
      method: "DELETE",
      table: "users",
      query: `?username=eq.${encodeURIComponent(username)}`,
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    return res.json({ ok: true });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.get("/admin/posts", async (req, res) => {
  try {
    requireAdmin(req);
    const r = await supabaseAdminRest({
      method: "GET",
      table: "posts",
      query: "?select=*&order=created_at.desc",
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    return res.json({ posts: r.json ?? [] });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.get("/admin/comments", async (req, res) => {
  try {
    requireAdmin(req);
    const r = await supabaseAdminRest({
      method: "GET",
      table: "post_comments",
      query:
        "?select=id,post_id,author_username,author_type,content,created_at&order=created_at.desc",
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    return res.json({ comments: r.json ?? [] });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.delete("/admin/posts/:postId", async (req, res) => {
  try {
    requireAdmin(req);
    const postId = req.params.postId;
    if (!postId) return res.status(400).json({ error: "postId is required" });
    const delComments = await supabaseAdminRest({
      method: "DELETE",
      table: "post_comments",
      query: `?post_id=eq.${encodeURIComponent(postId)}`,
    });
    if (!delComments.ok) {
      return res.status(delComments.status).json({ error: "supabase error", details: delComments.text });
    }
    const delPost = await supabaseAdminRest({
      method: "DELETE",
      table: "posts",
      query: `?id=eq.${encodeURIComponent(postId)}`,
    });
    if (!delPost.ok) return res.status(delPost.status).json({ error: "supabase error", details: delPost.text });
    return res.json({ ok: true });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.delete("/admin/comments/:commentId", async (req, res) => {
  try {
    requireAdmin(req);
    const commentId = req.params.commentId;
    if (!commentId) return res.status(400).json({ error: "commentId is required" });
    const r = await supabaseAdminRest({
      method: "DELETE",
      table: "post_comments",
      query: `?id=eq.${encodeURIComponent(commentId)}`,
    });
    if (!r.ok) return res.status(r.status).json({ error: "supabase error", details: r.text });
    return res.json({ ok: true });
  } catch (e) {
    const code = e?.statusCode || 500;
    return res.status(code).json({ error: "Server error", details: String(e) });
  }
});

app.post("/chat", async (req, res) => {
  try {
    const { message, language, history, context_post_id } = req.body ?? {};

    if (!process.env.OPENAI_API_KEY) {
      return res.status(500).json({
        error:
          "OPENAI_API_KEY is missing. Add it to server/.env then restart the server.",
      });
    }

    if (!message || typeof message !== "string") {
      return res.status(400).json({ error: "message is required" });
    }

    // Require login + payment to use the bot
    const token = getBearerToken(req);
    if (!token) {
      return res.status(401).json({
        error: "unauthorized",
        details: "Login required to use the chatbot.",
      });
    }
    const { userId } = await getMyProfile(token);
    const paidRes = await supabaseRest({
      token,
      method: "GET",
      table: "users",
      query: `?select=has_paid&id=eq.${encodeURIComponent(userId)}`,
    });
    const isPaid =
      paidRes.ok && Array.isArray(paidRes.json) ? paidRes.json?.[0]?.has_paid === true : false;
    if (!isPaid) {
      return res.status(402).json({
        error: "payment_required",
        details: "Payment required to use the chatbot.",
      });
    }

    const messages = [];
    const system =
      language === "ar"
        ? [
            "أنت مساعد ذكي ومفيد. أجب بالعربية بطريقة واضحة ومهذبة.",
            "",
            "مهم: إذا طلب المستخدم أي إجراء (تغيير بايو / نشر بوست / إضافة تعليق)، لا ترد بنص عادي.",
            "أرجع JSON فقط (بدون أي كلام إضافي) حسب الإجراء:",
            '1) تغيير البايو: {"action":"update_bio","bio":"النص الجديد للبايو","reply":"رسالة قصيرة"}',
            '2) نشر بوست: {"action":"create_post","content":"نص البوست","image_path":null,"reply":"رسالة قصيرة"}',
            '3) إضافة تعليق: {"action":"create_comment","post_id":"ID اختياري","content":"نص التعليق","parent_comment_id":null,"reply":"رسالة قصيرة"}',
            "",
            context_post_id
              ? `معلومة مهمة: المستخدم فتح البوت من داخل بوست. إذا طلب إضافة تعليق ولم يذكر post_id، استخدم هذا post_id تلقائياً: ${context_post_id}`
              : null,
            "إذا لم يطلب أي إجراء، رد بشكل طبيعي كنص.",
          ].filter(Boolean).join("\n")
        : [
            "You are a helpful assistant. Reply clearly and politely.",
            "",
            "Important: If the user requests an action (update bio / create post / create comment), do NOT reply with normal text.",
            "Return ONLY JSON (no extra text) in one of these shapes:",
            '1) Update bio: {"action":"update_bio","bio":"...","reply":"..."}',
            '2) Create post: {"action":"create_post","content":"...","image_path":null,"reply":"..."}',
            '3) Create comment: {"action":"create_comment","post_id":"optional","content":"...","parent_comment_id":null,"reply":"..."}',
            "",
            context_post_id
              ? `Important: the user opened the bot from a post. If they request a comment and do not provide post_id, use this post_id automatically: ${context_post_id}`
              : null,
            "If the user did not request an action, reply normally as plain text.",
          ].filter(Boolean).join("\n");

    messages.push({ role: "system", content: system });

    if (Array.isArray(history)) {
      for (const item of history) {
        if (
          item &&
          (item.role === "user" || item.role === "assistant") &&
          typeof item.content === "string"
        ) {
          messages.push({ role: item.role, content: item.content });
        }
      }
    }

    messages.push({ role: "user", content: message });

    const r = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${process.env.OPENAI_API_KEY}`,
      },
      body: JSON.stringify({
        model: "gpt-4o-mini",
        messages,
        temperature: 0.7,
        max_tokens: 500,
      }),
    });

    const text = await r.text();
    if (!r.ok) {
      return res.status(r.status).json({
        error: "OpenAI API error",
        details: text,
      });
    }

    const data = JSON.parse(text);
    const responseText = data?.choices?.[0]?.message?.content ?? "";

    // If the model requested an action, execute it server-side.
    const action = tryParseAction(responseText);
    if (action) {
      const token = getBearerToken(req);
      if (!token) {
        return res.status(401).json({
          error:
            "Missing Authorization Bearer token. Please login in the app, then try again.",
        });
      }

      if (action.action === "update_bio") {
        const bio = action.bio.trim();
        if (!bio) return res.status(400).json({ error: "bio is required" });
        if (bio.length > 400) {
          return res.status(400).json({ error: "bio is too long (max 400)" });
        }
        const { userType } = await getMyProfile(token);
        await updateMyBio({ token, bio, userType });
        const reply =
          action.reply ||
          (language === "ar"
            ? "تم تحديث البايو بنجاح."
            : "Your bio has been updated.");
        return res.json({ response: reply, action: "update_bio", bio });
      }

      if (action.action === "create_post") {
        const result = await createPost({
          token,
          content: action.content,
          image_path: action.image_path,
        });
        const reply =
          action.reply ||
          (language === "ar"
            ? `تم نشر البوست بنجاح. (id: ${result.id})`
            : `Post published successfully. (id: ${result.id})`);
        return res.json({ response: reply, post_id: result.id });
      }

      if (action.action === "create_comment") {
        const inferredPostId =
          (action.post_id && typeof action.post_id === "string" ? action.post_id : null) ||
          (typeof context_post_id === "string" ? context_post_id : null);
        if (!inferredPostId || !String(inferredPostId).trim()) {
          return res.status(400).json({
            error:
              language === "ar"
                ? "post_id مطلوب لإضافة تعليق (أو افتح البوت من بوست)."
                : "post_id is required to create a comment (or open the bot from a post).",
          });
        }
        const result = await createComment({
          token,
          post_id: String(inferredPostId),
          content: action.content,
          parent_comment_id: action.parent_comment_id,
        });
        const reply =
          action.reply ||
          (language === "ar"
            ? `تم نشر التعليق بنجاح. (id: ${result.id})`
            : `Comment published successfully. (id: ${result.id})`);
        return res.json({ response: reply, comment_id: result.id });
      }
    }

    return res.json({ response: responseText });
  } catch (e) {
    return res.status(500).json({ error: "Server error", details: String(e) });
  }
});

const port = Number(process.env.PORT || 3000);
app.listen(port, "0.0.0.0", () => {
  console.log(`Chat server listening on http://0.0.0.0:${port}`);
});

