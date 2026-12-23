此函数已部署到 Everflow Study。函数自行通过 Auth 核实登录用户，再通过 ztb_manage 核对站长权限，部署时使用 verify_jwt=false。站点发布流程仅部署页面，不会自动部署函数。不要把服务端密钥或密码写入代码或日志。
