
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "graphql_public": {
          Tables: {
            [_ in never]: never
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "graphql":
{ Args: { "extensions"?: Json,"operationName"?: string,"query"?: string,"variables"?: Json }; Returns: Json
                           }
          }
          Enums: {
            [_ in never]: never
          }
          CompositeTypes: {
            [_ in never]: never
          }
        },"public": {
          Tables: {
            "branches": {
                  Row: {
                    "address": string | null,"created_at": string,"gym_id": string,"id": string,"is_active": boolean,"is_public": boolean,"location": unknown,"municipality": string | null,"name": string,"opening_hours": string | null,"province": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "address"?: string | null,"created_at"?: string,"gym_id": string,"id"?: string,"is_active"?: boolean,"is_public"?: boolean,"location"?: unknown,"municipality"?: string | null,"name": string,"opening_hours"?: string | null,"province"?: string | null
                  }
                  Update: {
                    "address"?: string | null,"created_at"?: string,"gym_id"?: string,"id"?: string,"is_active"?: boolean,"is_public"?: boolean,"location"?: unknown,"municipality"?: string | null,"name"?: string,"opening_hours"?: string | null,"province"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "branches_gym_id_fkey"
      columns: ["gym_id"]
isOneToOne: false
      referencedRelation: "gyms"
      referencedColumns: ["id"]
    }
                  ]
                },"gym_staff": {
                  Row: {
                    "branch_id": string | null,"created_at": string,"gym_id": string,"id": string,"role": Database["public"]['Enums']["gym_role"],"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "branch_id"?: string | null,"created_at"?: string,"gym_id": string,"id"?: string,"role": Database["public"]['Enums']["gym_role"],"user_id": string
                  }
                  Update: {
                    "branch_id"?: string | null,"created_at"?: string,"gym_id"?: string,"id"?: string,"role"?: Database["public"]['Enums']["gym_role"],"user_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "gym_staff_branch_fkey"
      columns: ["gym_id","branch_id"]
isOneToOne: false
      referencedRelation: "branches"
      referencedColumns: ["gym_id","id"]
    },{
      foreignKeyName: "gym_staff_gym_id_fkey"
      columns: ["gym_id"]
isOneToOne: false
      referencedRelation: "gyms"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "gym_staff_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"gyms": {
                  Row: {
                    "accepted_currencies": (Database["public"]['Enums']["currency"])[],"created_at": string,"id": string,"name": string,"slug": string,"timezone": string
                  }
                  ComputedFields: never
                  Insert: {
                    "accepted_currencies": (Database["public"]['Enums']["currency"])[],"created_at"?: string,"id"?: string,"name": string,"slug": string,"timezone"?: string
                  }
                  Update: {
                    "accepted_currencies"?: (Database["public"]['Enums']["currency"])[],"created_at"?: string,"id"?: string,"name"?: string,"slug"?: string,"timezone"?: string
                  }
                  Relationships: [
                    
                  ]
                },"members": {
                  Row: {
                    "created_at": string,"email": string | null,"first_name": string,"gym_id": string,"id": string,"is_active": boolean,"last_name": string,"phone": string | null,"user_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"email"?: string | null,"first_name": string,"gym_id": string,"id"?: string,"is_active"?: boolean,"last_name": string,"phone"?: string | null,"user_id"?: string | null
                  }
                  Update: {
                    "created_at"?: string,"email"?: string | null,"first_name"?: string,"gym_id"?: string,"id"?: string,"is_active"?: boolean,"last_name"?: string,"phone"?: string | null,"user_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "members_gym_id_fkey"
      columns: ["gym_id"]
isOneToOne: false
      referencedRelation: "gyms"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "members_user_id_fkey"
      columns: ["user_id"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                },"profiles": {
                  Row: {
                    "created_at": string,"first_name": string | null,"height_m": number | null,"id": string,"last_name": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string,"first_name"?: string | null,"height_m"?: number | null,"id": string,"last_name"?: string | null
                  }
                  Update: {
                    "created_at"?: string,"first_name"?: string | null,"height_m"?: number | null,"id"?: string,"last_name"?: string | null
                  }
                  Relationships: [
                    
                  ]
                }
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "gym_member_names":
{ Args: { "gym_id": string }; Returns: {
              "first_name": string,"id": string,"last_name": string
            }[]
                           },
"gym_staff_names":
{ Args: { "gym_id": string }; Returns: {
              "branch_id": string,"first_name": string,"last_name": string,"role": Database["public"]['Enums']["gym_role"],"staff_id": string,"user_id": string
            }[]
                           },
"is_gym_member":
{ Args: { "gym_id": string }; Returns: boolean
                           },
"is_gym_staff":
{ Args: { "gym_id": string,"roles": (Database["public"]['Enums']["gym_role"])[] }; Returns: boolean
                           },
"nearby_branches":
{ Args: { "lat": number,"lng": number,"radius_km": number }; Returns: {
              "address": string,"branch_id": string,"branch_name": string,"distance_km": number,"gym_id": string,"gym_name": string,"latitude": number,"longitude": number,"municipality": string,"opening_hours": string,"province": string
            }[]
                           }
          }
          Enums: {
            "currency": "CUP"|"USD"|"EUR","gym_role": "owner"|"reception"|"trainer"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "graphql_public": {
          Enums: {
            
          }
        },"public": {
          Enums: {
            "currency": ["CUP", "USD", "EUR"],"gym_role": ["owner", "reception", "trainer"]
          }
        }
} as const
