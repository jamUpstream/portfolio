"use client";

import { useId, useState } from "react";
import { signIn } from "@/lib/admin/actions";
import adminStyles from "@/app/admin/admin.module.css";
import styles from "@/app/admin/login/login.module.css";
import { ActionForm, Field } from "./form";

export function LoginForm() {
  const passwordId = useId();
  const [showPassword, setShowPassword] = useState(false);

  return <div className={styles.formArea}>
    <ActionForm action={signIn} submit="Sign in" inlineError>
      <Field name="email" label="Email" type="email" autoComplete="username" />
      <div className={adminStyles.field}>
        <label htmlFor={passwordId}>Password</label>
        <div className={styles.passwordControl}>
          <input id={passwordId} name="password" type={showPassword ? "text" : "password"}
            autoComplete="current-password" maxLength={1024} required />
          <button type="button" className={styles.reveal} aria-controls={passwordId}
            aria-label={showPassword ? "Hide password" : "Show password"}
            onClick={() => setShowPassword(value => !value)}>{showPassword ? "Hide" : "Show"}</button>
        </div>
      </div>
    </ActionForm>
  </div>;
}
